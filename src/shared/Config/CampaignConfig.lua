--!strict
--[[
	CampaignConfig — every number Campaign is tuned by.

	CAMPAIGN is the third mode. Light the LIGHT TOWERS along the route one after
	another; once every one has been lit, power flows to the map's RADIO MAST
	(the "Finale Beacon" model the map's author places). Power it on, survive the
	finale horde, and leave on the helicopter. There is no fifteen-minute
	clock: the wave ladder keeps climbing until the team gets out or goes down.

	── WHY THIS IS NOT IN GameModeConfig ───────────────────────────────────────
	scripts/economy.py reads every wave row after `GameModeConfig.Waves = {`, and
	audit rule 17 reads every duration/breather pair in that file. The finale
	rows below would be counted as Classic waves by both. Nothing parses this
	file but the game and scripts/campaign_*.py.

	── WORDS ───────────────────────────────────────────────────────────────────
	Player-facing text lives in Copy. A light tower is never called a beacon in
	any string: the Crossroads side puzzle owns that word, and two "light the
	beacons" objectives on one screen is one too many. The Finale Beacon is the
	RADIO MAST on screen for the same reason.
]]

local Enums = require(script.Parent.Parent.Enums)
local MapConfig = require(script.Parent.MapConfig)

local CampaignConfig = {}

-- Off hides the mode on the menu and refuses it in matchmaking. Classic and
-- Versus never read anything in this file. On from alpha52, when the mode went
-- on the menu; off again hides it everywhere at once without touching anything
-- else (the cutscene preview reads Debug and Cutscene, never this).
CampaignConfig.Enabled = true

-- Must equal GameModeConfig.Modes.Campaign and MapConfig.CampaignMode;
-- scripts/campaign_ladder.py fails the build if the three ever disagree.
CampaignConfig.Mode = "Campaign"

--[[ Whether the map's own side objectives (Zombieville's generators, Clinton's
     vault) are there in Campaign too, as optional detours for their loot. Off by
     the owner's choice: loot rooms are Classic's, and Campaign is its towers and
     the way out. Crossroads' beacon puzzle is off in Campaign whatever this says:
     see PuzzleService.arm. ]]
CampaignConfig.SidePuzzles = false

--[[ Playtesting only. QuickTest lights towers four times faster and makes each
     finale wave 20 s. DrawSites leaves a small coloured marker at every
     candidate tower site and at the landing zone, in Workspace.FL_Campaign. ]]
CampaignConfig.Debug = table.freeze({
	QuickTest = false,
	DrawSites = false,
	--[[ true: no light tower asks for its puzzle (TowerPuzzles, below), so each
	     unlocks straight to its white ring, as it did before the puzzles. The
	     spots are still chosen at prep, warned about and drawn by DrawSites:
	     orange the chosen spot, yellow its spares, grey the spots refused (the
	     reason in the cube's name), cyan the junction box. QuickTest never
	     touches the puzzles. Off before you publish. ]]
	SkipPuzzles = false,
	--[[ THE ESCAPE'S PREVIEW: the helicopter cutscene on YOUR screen, which then
	     fades back to the round. Only in Studio: a published game never plays
	     it, whatever these two say.

	     PreviewReplayKey plays it whenever you press it, in any round,
	     Campaign included (not through Campaign's own escape), whatever
	     PreviewCutscene says. PreviewCutscene also plays it by itself 1.5 s
	     into a Classic or Versus round (never by itself in Campaign, which
	     flies the real one at its end); off as committed, now that the real
	     escape is in the game.

	     Alone in the server it holds the round still while it plays, with the
	     solo pause the pause menu asks for (see PauseService), so the horde,
	     the Director and the round clock stop; that is why it only starts by
	     itself when you are alone. In company the round goes on around you
	     while it plays, and you cannot move or shoot until it ends. Never for
	     the infected side of Versus. On a map with a Finale Beacon your own
	     character is first moved beside the mast, which everybody sees, as
	     they would see you walk there; the helicopter, the stand-ins and the
	     camera are this screen only. ]]
	PreviewCutscene = false,
	PreviewReplayKey = Enum.KeyCode.F8,
})

--[[ The model contract. See docs/CAMPAIGN.md. Names are matched forgivingly
     (case, spaces, punctuation and one trailing "s" folded; digits kept). ]]
CampaignConfig.Models = table.freeze({
	-- ReplicatedStorage > Assets > Category > <name>, then ServerStorage > Assets.
	Category = "Objectives",
	LightTower = "Light Tower",
	Helicopter = "Helicopter",

	-- Placed in the map by its author; found inside the live map only.
	FinaleBeacon = "Finale Beacon",
	RedBeaconLight = "Red Beacon Light",
	PowerSwitch = "Power Switch",
	HelicopterPad = "Helicopter Pad",
	TowerSpot = "Light Tower Spot",
	-- Optional, numbered by tower like the spots above: where that tower's fuse,
	-- note or tag goes (TowerPuzzles). An unnumbered one goes to the nearest
	-- tower. Hidden for the round.
	PuzzleSpot = "Light Tower Puzzle Spot",

	-- A tower's named children.
	Base = "Base",
	Lamp = "Lamp",
	Strobe = "Strobe",
	Panel = "Panel",

	-- Where Campaign puts what it builds: outside the map, so nothing that
	-- searches the map (the puzzles, the events, destruction) ever finds it.
	WorldFolder = "FL_Campaign",
	RuntimeFolder = "FL_CampaignRuntime", -- in ReplicatedStorage
	PlacedTowerName = "FL Light Tower %d",
	-- What a light tower's puzzle puts up, numbered by tower (Campaign/TowerPuzzleProps).
	JunctionName = "FL Junction Box %d",
	CaseName = "FL Fuse Case %d",
	FuseName = "FL Fuse %d",
	CarriedName = "FL Carried Fuse", -- at the carrier's hip, inside their character
	CanName = "FL Fuel Can %d", -- numbered like all of these by its tower, however many there are of it
	KeyName = "FL Box Key %d",
	KeyMarkName = "FL Key Mark %d", -- over the head of the one who has it
	CarriedCanName = "FL Carried Fuel Can",
	CarriedKeyName = "FL Carried Key",
	NoteName = "FL Code Note %d",
	TagName = "FL Switch Tag %d",
	MarkerName = "FL Puzzle Marker %d", -- the amber circle and its column

	TowerMinHeight = 6, -- a supplied tower outside this band is scaled
	TowerMaxHeight = 30,
	TowerTarget = 13,
	HelicopterMinLength = 20, -- likewise, on the longest side
	HelicopterMaxLength = 90,
	HelicopterTarget = 46,
})

CampaignConfig.Ladder = table.freeze({
	-- Waves 1 to 14 of GameModeConfig.Waves. Retuning Classic retunes these:
	-- same horde, same bosses on 5, 8 and 11.
	Rows = 14,
	--[[ But each lasts longer here. Classic is a clock, and went from 17 minutes
	     to 15 (alpha 79y); this is a job to be done, and a slow team needs the
	     time it always had before Overtime. So a wave and its breather are this
	     many times Classic's (CampaignConfig.waveSeconds). ]]
	Longer = 17 / 15,
	--[[ And the team has its hands full with the towers. The next special is
	     waited for this many times as long as in Classic, and where a wave lets
	     several be alive at once it lets this many fewer. ]]
	SpecialsLater = 1.5,
	SpecialsFewer = 1,
	-- FL_WaveIndex never shows more than this before the finale.
	StageCap = 14,
	BuildAhead = 6, -- overtime waves built at round start
	ExtendWhenLeft = 3, -- entries left before more are appended
	ExtendBy = 4,
	OvertimePopulationStep = 0.06,
	OvertimePopulationCap = 0.60,
	OvertimeSpawnStep = 0.04,
	OvertimeSpawnCap = 0.40,
	OvertimeSpecialEvery = 3,
	OvertimeSpecialCap = 2,
	OvertimeIntervalStep = 1,
	OvertimeIntervalFloor = 14,
	OvertimeTankEvery = 3,
	OvertimeName = "Overtime",
	OvertimeAnnouncement = "THE DARK IS WINNING",
	OvertimeTankAnnouncement = "TANK INBOUND",
})

-- How long a wave or a breather of Classic's lasts here, in whole seconds.
function CampaignConfig.waveSeconds(seconds: number): number
	return math.floor(seconds * CampaignConfig.Ladder.Longer + 0.5)
end

CampaignConfig.Clock = table.freeze({
	--[[ FL_RoundEndsAt before the finale. Campaign has no end time, but every
	     client reads 0 as "no round" (WaveController hides on it), so this
	     far-future stamp is published instead and nothing displays it. ]]
	NoClockHorizon = 86400,
})

CampaignConfig.Towers = table.freeze({
	Count = 3,
	LongRouteCount = 4,
	LongRoute = 900, -- studs of FL_FlowNode route
	MaxTowers = 5,

	Radius = 14, -- the ring, EVAC's circle size
	RadiusHeight = 10,
	Tick = 0.2,

	BaseSeconds = { 12, 16, 20, 24, 28 }, -- by tower order
	WorkerStep = 0.5,
	MaxWorkers = 4,
	ContestBase = 2,
	BossContestWeight = 6,
	ProgressQuantum = 0.02,
	UnlockDelay = 3,

	KindleLure = table.freeze({ Radius = 150, Seconds = 10 }),
	HalfLure = table.freeze({ Radius = 180, Seconds = 10 }),
	LureLimit = { 4, 6, 8, 10, 10, 10, 10, 10 }, -- by roster
	HalfPanicWaves = { 0, 0, 1, 1, 1, 2, 2, 2 }, -- by roster; towers 2+, first lighting; 0 is the wave's own wall
	LitCalm = 18, -- seconds with nobody new when a tower comes on for the first time

	-- What the first lighting drops, by tower order: { slot, item } pairs.
	Cache = table.freeze({
		table.freeze({ table.freeze({ Enums.Slot.Pills, Enums.PillItem.PainPills }) }),
		table.freeze({
			table.freeze({ Enums.Slot.Health, Enums.HealthItem.Medkit }),
			table.freeze({ Enums.Slot.Throwable, Enums.Throwable.PipeBomb }),
		}),
		table.freeze({
			table.freeze({ Enums.Slot.Health, Enums.HealthItem.Medkit }),
			table.freeze({ Enums.Slot.Throwable, Enums.Throwable.Molotov }),
		}),
		table.freeze({
			table.freeze({ Enums.Slot.Health, Enums.HealthItem.Medkit }),
			table.freeze({ Enums.Slot.Pills, Enums.PillItem.PainPills }),
		}),
		table.freeze({
			table.freeze({ Enums.Slot.Health, Enums.HealthItem.Medkit }),
			table.freeze({ Enums.Slot.Pills, Enums.PillItem.PainPills }),
		}),
	}),
	CacheRing = 3,

	KnockEnabled = true,
	KnockSeconds = 2.5,
	KnockWarnAt = 1.2,
	KnockKinds = table.freeze({
		[Enums.Infected.Tank] = true,
		[Enums.Infected.Metallic] = true,
		[Enums.Infected.BacteriaMonster] = true,
	}),
	ThreatSayCooldown = 20,
	OverrunEnabled = true,
	OverrunCount = { 6, 7, 8, 9, 10, 10, 10, 10 }, -- by roster
	OverrunSeconds = 8,
	BlownCooldown = 6,
	RelightFactor = 0.5,

	-- The dark spreads: per tower that has been lit and is out now.
	DarkPopulation = 0.10,
	DarkSpawn = 0.10,
	DarkCap = 0.30,
	DarkSky = 0.04,
	DarkSkyCap = 0.12,

	NestClearance = 80,
	RespawnRing = 7,

	BrightnessMin = 1.8,
	BrightnessMax = 3.4,
	BrightnessRefresh = 10,
	BeamHeight = 140,
	LocatorBeamWidth = 2, -- the amber light over the tower to go to, seen over the roofs
	LitBeamWidth = 2.4, -- and over a lit one, twice this at the top
	RingTransparency = 0.6,

	-- Phones keep the spotlights of this many lit towers, nearest first, and
	-- none past LightCullDistance. Lenses stay Neon either way.
	MobileLitLights = 2,
	LightCullDistance = 260,
})

CampaignConfig.Sites = table.freeze({
	Fractions = table.freeze({
		[3] = { 0.20, 0.50, 0.80 },
		[4] = { 0.15, 0.40, 0.65, 0.90 },
		[5] = { 0.12, 0.31, 0.50, 0.69, 0.88 },
	}),
	NoFlowTargets = { 100, 220, 340, 460, 580 },
	FirstBandMin = 50,
	FirstBandMax = 160,
	MinSpacing = 90,
	MaxHop = 300,
	SpawnClearance = 40,
	WallyClearance = 20,
	BenchClearance = 16, -- from the workbench's own box: a ring's width, and a step to get past
	FlowLeash = 60,
	NoFlowReach = 250,
	Jitter = 20,
	SourcePenalty = table.freeze({
		SupplyDrop = 0,
		Pad = 5,
		Flow = 10,
		SpawnNode = 15,
		Crate = 15,
		Ring = 25,
	}),
	CrateOffset = 8,
	RingRadii = { 60, 120, 180, 240, 300 },
	RingBearings = 12,
	FloorDrop = 12,
	OpenRays = 8,
	OpenHeight = 3,
	OpenStrict = { 6, 10 }, -- rays, studs
	OpenRelaxed = { 4, 6 },
	OpenPenaltyRelaxed = 15,
	OpenPenaltyAny = 30,
	HeadroomNeed = 16,
	HeadroomPenalty = 25,
	Footprint = Vector3.new(13, 5, 9),
	FootprintLift = 3,
	FootprintLargest = 2,
})

--[[ FIND THE WAY OUT (Campaign/Maze, Campaign/WorkLights): the server walks the maze from the spawn on foot, and the work
     lights, what their puzzles ask for and the cable to them go on floor that walk reached. Distances are on foot
     unless they say otherwise. ]]
CampaignConfig.Maze = table.freeze({
	Lights = 3,
	Pitch = 6, -- studs between two places the walk looks at: a doorway wide (StartPads' own)
	MostCells = 2500, -- nearest on foot first, so a cut-off walk is still a whole one
	MostSeconds = 0.35, -- and no longer than this at a map load
	LongWalk = 320, -- the lights are laid along at most this many studs of walking
	At = table.freeze({ 0.28, 0.58, 0.88 }), -- of the longest walk there is, up to LongWalk
	FirstMin = 48, -- from the spawn: never in the start room
	Apart = table.freeze({ 60, 44, 30 }), -- in a straight line between two lights; the next when a light finds no place
	Tests = 60, -- most places measured per light
	HeadRoom = 8.4, -- the work light is 7.4 high
	Radius = 9, -- its circle
	Thing = table.freeze({ 24, 42 }), -- from the light to its fuse, note or tag, and it is outside the circle
	ThingApart = 14,
	Rooms = 4, -- ceiling lamps per light
	RoomReach = 34, -- from the light to the furthest of them
	Cable = 0.35, -- studs wide
})

--[[ Each light tower's puzzle: the job a team clears before its ring takes
     workers (docs/CAMPAIGN.md, Lighting a tower). A tower that unlocks with
     one is SEALED, its ring blue-grey, while a junction box bolted beside
     its Panel says what is wrong; solved, it goes Dark and charges exactly
     as before. Which one it asks for, and how hard it is, is the Ladder's
     (below), and a relight never asks again. Random events go on as ever
     while a team works one. Debug.SkipPuzzles turns them off for a playtest.

     No answer lives here (this file is Shared): the code and the switch
     order are rolled on the server, by Level/Puzzles/TowerCode and
     TowerOrder, from the same values the note and the tag are printed
     from. ]]
CampaignConfig.TowerPuzzles = table.freeze({
	Enabled = true, -- false: every tower unlocks straight to its white ring
	--[[ THE LADDER. Every round deals its towers other puzzles, and each tower the
	     team has lit makes the next one's harder: a tower's level is one more than
	     the towers lit before it unlocks, 1 to 5, and picks the column in every row
	     below (Campaign/TowerPuzzleDeal). A round never has the same puzzle twice,
	     starts with one of First, never the one the round before it started with, and
	     mixes both sorts: those you walk for (Walks) and those done on a board at the
	     box (PanelKinds), never two more of one than of the other. Level 1 of a puzzle
	     that was here before the ladder is what it was then.

	     Enabled = false: the puzzles of Kinds, in that order, none of them harder than
	     the first, and nothing of the new ones on any screen. ]]
	Ladder = table.freeze({
		Enabled = true,
		First = { "Fuse", "Fuel", "Echo" },
		Walks = { "Fuse", "Code", "Switches", "Fuel", "Key" },
		-- The fuse's board: its size, how long the way across is, and the fewest turns it may need.
		FuseColumns = { 4, 4, 5, 5, 5 },
		FuseRows = { 3, 3, 3, 4, 4 },
		FuseRouteLeast = { 6, 6, 7, 7, 9 },
		FuseRouteMost = { 9, 10, 11, 11, 13 },
		FuseTurnsLeast = { 8, 10, 12, 13, 16 },
		FuseTurnsMost = { 14, 16, 18, 19, 23 },
		CodeDigits = { 3, 4, 4, 5, 5 },
		CodeHalvesFrom = 4, -- from this level on the note is torn in two
		Switches = { 4, 5, 5, 6, 6 },
		Cans = { 1, 2, 2, 3, 3 },
		CansAlone = 2, -- and never more than this for somebody alone
		KeyHealth = { 2, 2.5, 3, 4, 5 }, -- times a plain zombie's
		KeyGuards = { 0, 0, 2, 3, 4 }, -- how many stay round him
		-- Nobody has got a board done for this long after it was first opened: it is let through.
		BoardLetThrough = 240,
	}),

	-- With the ladder off, by tower order and wrapping past the end: the fuse, the code
	-- and the switches, then one of OldPanels each for towers 4 and 5, never the same.
	Kinds = { "Fuse", "Code", "Switches", "Panel", "Panel" },
	OldPanels = { "WireMatch", "VoltageMatch", "PhaseAlign" },
	-- The boards a tower can get. Never BreakerOrder (too like the switches) or
	-- PressureValve (a reflex, with no Reduce Motion version). One that
	-- GeneratorConfig.Kind does not have is never dealt.
	PanelKinds = { "WireMatch", "VoltageMatch", "PhaseAlign", "Echo", "Dial", "Crank" },

	--[[ Where the fuse, the note and the tag go, chosen at prep
	     (Campaign/TowerPuzzleSpots) and built only when the tower unlocks.
	     An author's numbered Light Tower Puzzle Spot wins. Otherwise the
	     candidates are free item pads and ring samples SpotMin to SpotMax
	     flat studs from the ring's centre, scored toward SpotTarget and the
	     side the team comes from, and measured cheapest test first. With
	     none passing, the ring just outside the tower's (NearRadii), then
	     the junction box itself: a tower is never sealed for good. ]]
	SpotMin = 20,
	SpotMax = 50,
	SpotTarget = 32,
	SpotRadii = { 24, 30, 36, 42, 48 },
	SpotBearings = 16,
	NearRadii = { 16, 18 }, -- the fallback, just outside the ring
	SpotBudget = 40, -- most candidates measured per tower
	SpotKeep = 6, -- passing spots kept: the chosen one and its spares for the unlock
	RayBudget = 1500, -- most raycasts and box queries per tower, so the prep never hitches
	SpotRise = 6, -- floor within this of the ring's: never a roof, a ledge or under the map
	SpotRoom = Vector3.new(3, 4, 3), -- nothing solid in it: never in a wall or a prop
	SpotSky = 40, -- open air this high over it for the "in the open" tier
	SpotPathStep = 3, -- a floor probe this often on the way from the ring's edge
	SpotStepUp = 2.5, -- more is a wall or a fence
	SpotStepDown = 4, -- more is a gap or a drop
	SpotKnee = 1.5, -- the heights the way is swept at between probes
	SpotChest = 3.5,
	DetourAngle = 25, -- a blocked way may bend once, this many degrees either side,
	DetourAt = 0.6, -- at this fraction of the way out
	SpotFromOther = 22, -- from another tower's ring centre
	SpotFromMast = 14, -- from the radio mast's foot, and outside its bounds
	SpotFromWally = 10,
	SpotFromBench = 4, -- from the workbench's own box
	SpotFromSpawn = 12,
	SpotFromSpot = 10, -- from another tower's puzzle spot
	SpotApproachPenalty = 8, -- per 90 degrees from the side the team comes from
	SpotPadBonus = 4,
	SpotJitter = 6,
	MarkerReach = 60, -- an unnumbered Light Tower Puzzle Spot goes to the nearest tower this near
	MarkerDrop = 50, -- the thing stands on the floor up to this far under its marker

	-- The junction box, on the generator housing beside the tower's Panel.
	JunctionSize = Vector3.new(2, 2.4, 0.9),
	JunctionFromPanel = 3.2,
	JunctionHeight = 3.55, -- its centre over the ring's floor, clear of the wheel fender's trim and under the housing's roof

	-- The marker: an amber circle round a point near the thing, never on it.
	SearchRadius = 9,
	SearchOffset = { 3, 7 }, -- the circle's centre is this far from the thing
	DroppedRadius = 5, -- a dropped fuse's circle, centred on it
	SearchBeam = 14, -- the amber column's height
	ItemGlow = 8, -- the range of the fuse's light, and the note's and the tag's

	-- The fuse, and every other thing that is carried to a box: at the hip, in no inventory slot.
	FuseClaimRange = 12, -- PickupRange + 2, as Wally's
	FuseIdleSeconds = 45, -- a carrier who moves less than FuseIdleMove for this long puts it down
	FuseIdleMove = 3,
	FuseReturnSeconds = 45, -- a dropped fuse left this long goes back to its case
	FuseSayGap = 10, -- the carrier says "Got the fuse." at most this often per tower
	--[[ Fitted, the fuse stays in its box, and the wires behind it are still to
	     connect (step Connect): a board of FuseColumns by FuseRows tiles, each
	     a piece of wire turned some way, dealt by Level/Puzzles/TowerFuse. A
	     tap turns one a quarter, and the current gets from the fuse to the lamp
	     along FuseRoute tiles or thereabouts. FuseTurns is the fewest turns a
	     dealt board may need, least and most: ten or so, which with a wrong one
	     here and there is a dozen, and ten to twenty seconds for somebody who
	     has never seen it (scripts/campaign_puzzles.py plays it). ]]
	FuseColumns = 4,
	FuseRows = 3,
	FuseRoute = { 6, 9 },
	FuseTurns = { 8, 14 },
	FuseTee = 0.2, -- how often a tile on the way has a third arm
	--[[ The clean job: connected in no more than the fewest turns and this many
	     over, one tile turned once round too often. The tower then starts
	     FuseCharge of its first bar full, and everyone in the round gets
	     EconomyConfig.CleanFuseBonus. ]]
	FuseSlack = 4,
	FuseCharge = 0.3,
	FuseCooldown = 0.5, -- between two claims from one player that the lamp is lit
	-- Nobody has connected it for this long (a board that will not open on somebody's screen, say): it is let through.
	FuseLetThrough = 120,

	--[[ The fuel: cans carried as the fuse is, one to a player, and poured in at the
	     box with USE held down. Let go of half way, what was poured stays poured. ]]
	PourSeconds = 2.5,

	--[[ The key: on a plain zombie who walks about in a circle of KeyRadius. Beyond
	     KeyLeash of its middle he is called back into it, whoever he was after. ]]
	KeyRadius = 14,
	KeyLeash = 46,
	KeyCallEvery = 3,
	KeyNear = 26, -- with nobody this near him he is called back from KeyRadius already
	KeyAdopt = 40, -- one of the horde this near the circle gets the key; with none, one is made
	KeyAway = 90, -- not killed for this long he is fetched back into the circle; for as long again, the key is laid in it
	KeyBackAfter = 2, -- and gone, for whatever reason, another has it this soon
	KeyReturns = 2, -- this often, and then it is laid in the circle

	-- The code. Cooldowns and lockouts are each player's own.
	CodeDigits = 3,
	CodeCooldown = 1,
	CodeLockAfter = 5, -- wrong codes in a row...
	CodeLockSeconds = 10, -- ...lock that player out for this long

	-- The switches, in GeneratorConfig.Wires colours, the same way.
	SwitchCount = 4,
	SwitchCooldown = 1.5,
	SwitchLockAfter = 3,
	SwitchLockSeconds = 8,

	-- A board: after a FAULT the same deal comes back.
	PanelCooldown = 1.5,

	-- One act per player this often, any more dropped unanswered: under every cooldown.
	PacketFloor = 0.25,

	--[[ The code's note and the switches' tag. `print` is what the paper
	     itself shows, short enough to read in the world (at most 3 lines of
	     28 characters, scaled to fit the paper); `texts` are the whole page
	     a reader opens, one picked each round. Both are filled from one
	     roll: {tower} the tower's number, {code} the code as it is said
	     ("4 1 7"), {sequence} the colours in throw order, {tech} one of
	     PuzzleConfig's technicians, {date} and {line}. ]]
	Note = table.freeze({
		face = "Front",
		paper = Vector3.new(1.6, 2.0, 0.05),
		pixelsPerStud = 100,
		textSize = 28,
		font = "SpecialElite",
		prompt = "CODE NOTE",
		print = "LIGHT TOWER {tower}\nPANEL CODE\n{code}",
		texts = {
			"LIGHT TOWER {tower}\nJUNCTION BOX CODE\n\n{code}\n\n{line}\n\n- {tech}, MAINTENANCE",
			"NOTE TO NIGHT SHIFT ({date})\n\nTHE BOX ON TOWER {tower} IS LOCKED.\nCODE IS {code}.\n\n{line}\n\n{tech}",
			"TOWER {tower} - PANEL\n\nCODE: {code}\n\nDON'T LEAVE THIS LYING AROUND.\n\n{tech}, {date}",
		},
		-- One of the two halves of a torn one: {code} has a _ where the other half has the digit.
		halfPrompt = "TORN NOTE",
		halfPrint = "LIGHT TOWER {tower}\nHALF THE CODE\n{code}",
		halfTexts = {
			"LIGHT TOWER {tower}\nJUNCTION BOX CODE\n\n{code}\n\nTORN IN TWO. THE OTHER HALF\nHAS THE REST.\n\n- {tech}",
			"THE BOX ON TOWER {tower}: {code}\n\nI TORE IT IN TWO SO NOBODY\nFINDS ALL OF IT. LOOK CLOSE BY.\n\n{tech}, {date}",
		},
	}),
	Tag = table.freeze({
		face = "Front",
		paper = Vector3.new(1.2, 1.6, 0.05),
		pixelsPerStud = 100,
		textSize = 28,
		font = "SpecialElite",
		prompt = "SWITCH TAG",
		print = "TOWER {tower} SWITCHES\n{sequence}",
		texts = {
			"TOWER {tower} SWITCHES\n\nSET THEM IN THIS ORDER:\n{sequence}\n\nGET IT WRONG AND THEY ALL\nSNAP BACK.\n\n- {tech}",
			"DO NOT TOUCH\nUNLESS YOU KNOW THE ORDER\n\n{sequence}\n\n{line}\n\n{tech}, {date}",
			"START-UP ORDER, TOWER {tower}\n\n{sequence}\n\n{tech}",
		},
	}),
	-- What a page's {line} says: flavour, never a colour or a digit.
	Lines = {
		"KEEP IT LOCKED. PEOPLE KEEP STEALING THE DIESEL.",
		"IF THE LIGHTS GO, THEY COME. KEEP THEM ON.",
		"CHANGED IT AFTER THE LAST SHIFT. TELL NOBODY.",
		"THE GENERATOR IS LOUD. WORK FAST.",
		"RADIO SAYS A CHOPPER CAN SEE THESE FROM MILES OUT.",
	},
})

CampaignConfig.Finale = table.freeze({
	PowerOnSeconds = { 3, 3.5, 4, 4, 4, 4, 4, 4 }, -- by roster
	-- Where the prompt goes when the Finale Beacon has no Power Switch.
	SwitchDistances = { 5, 8, 11 },
	SwitchBearings = 8,
	SwitchUp = 3,
	SwitchBox = Vector3.new(2, 4, 2),

	RedColor = Color3.fromRGB(255, 34, 24),
	RedRange = 40,
	RedBrightness = 6,
	StandbyTransparency = 0.5,
	-- An aviation obstruction light: 40 flashes a minute, never fully off.
	PulsePeriod = 1.5,
	PulseOn = 0.5,
	PulseFloor = 0.25,
	StandbyPeriod = 3.0,
	StandbyOn = 0.2,
	StandbyFloor = 0.2,
	ProceduralRedSize = 1.2,
	ProceduralRedLift = 1.5,

	PowerLure = table.freeze({ Radius = 220, Seconds = 12 }),
	LureEvery = 15,
	Lure = table.freeze({ Radius = 180, Seconds = 10 }),
	LureBase = 8,
	LurePerPlayer = 2,
	LureCap = 24,
	PowerPanicWaves = { 0, 0, 1, 1, 1, 2, 2, 2 }, -- by roster

	ChopperCallAt = 60,
	LastCallAt = 10,
	SkyFloor = 0.85,
	UnlockFallbackStage = 6, -- when no tower could be placed
	QuickWaveSeconds = 20, -- Debug.QuickTest
	PowerFlowSeconds = 6,
})

--[[ The finale horde. Shaped like GameModeConfig.WaveDefinition so the round
     can hand them to the Director and to GameModeConfig.rollBosses unchanged.
     `index` is the STAGE each publishes, and index 15 is what lets the last
     one take Classic's rare-finale roll. No breathers: it is one fight. ]]
CampaignConfig.FinaleWaves = table.freeze({
	table.freeze({
		index = 13,
		name = "They Heard That",
		duration = 40,
		breather = 0,
		populationScale = 1.46,
		spawnRateScale = 1.28,
		maxSpecialsAlive = 4,
		specialInterval = 20,
		bosses = table.freeze({}),
		itemDropChance = 0,
		announcement = "THEY HEARD THAT",
	}),
	table.freeze({
		index = 14,
		name = "Hold The Mast",
		duration = 50,
		breather = 0,
		populationScale = 1.54,
		spawnRateScale = 1.32,
		maxSpecialsAlive = 4,
		specialInterval = 20,
		bosses = table.freeze({ Enums.Infected.Tank }),
		itemDropChance = 0,
		announcement = "HOLD THE MAST",
		-- Shown instead on a map with no radio mast (a light tower or the start sent the signal).
		signalName = "Hold The Line",
		signalAnnouncement = "HOLD THE LINE",
	}),
	table.freeze({
		index = 15,
		name = "Chopper Inbound",
		duration = 60,
		breather = 0,
		populationScale = 1.70,
		spawnRateScale = 1.40,
		maxSpecialsAlive = 5,
		specialInterval = 16,
		bosses = table.freeze({ Enums.Infected.Tank }),
		bossTier = "Apex",
		bossPool = table.freeze({ Enums.Infected.Metallic }),
		bossPoolChance = 0.5,
		itemDropChance = 0,
		announcement = "CHOPPER INBOUND",
	}),
})

--[[ FIND THE WAY OUT's exit door (Campaign/WayOut, on a map with MapConfig.wayOut): where it may be, when it
     opens, who has to be at it, and the short film through it. ]]
CampaignConfig.Door = table.freeze({
	OpenAt = 20, -- seconds left on the finale's clock when it opens
	Reach = 12, -- studs from the middle of it that count as "at the door"
	Together = 1, -- everybody has to be there this long
	WalkMin = 36, -- on foot from the last light
	WalkBest = 80,
	Cells = 90, -- most places a wall is looked for from
	Wide = 6.6, -- of flat wall
	High = 8.6,
	Clear = 9, -- studs of open floor in front
	Film = 4.5, -- seconds, black to white
	BlackWait = 1, -- as Cutscene.BlackWait: how long the server waits for every screen to be black
	--[[ Laid over FinaleWaves' three rows, in order (Ladder.finale): the lengths and the pressure stay. The
	     Monster is second because it walks and never runs, so it needs a minute to matter; the third row sends
	     no boss, or the map's own finale rule would send a second one. ]]
	Waves = table.freeze({
		table.freeze({ name = "They Heard That", announcement = "THEY HEARD THAT" }),
		table.freeze({
			name = "Hold The Door",
			announcement = "HOLD THE DOOR",
			bosses = table.freeze({ Enums.Infected.BacteriaMonster }),
			-- And said in place of it, as in FinaleWaves, in a round that got no door.
			signalName = "Hold The Line",
			signalAnnouncement = "HOLD THE LINE",
		}),
		table.freeze({
			name = "It's Opening",
			announcement = "IT'S OPENING",
			bosses = table.freeze({}),
			signalName = "One More Minute",
			signalAnnouncement = "ONE MORE MINUTE",
		}),
	}),
})

CampaignConfig.Landing = table.freeze({
	SearchRadius = 120,
	RingRadii = { 30, 45, 60, 80, 100 },
	Bearings = 12,
	Clearance = 14, -- open sky this far round the centre
	SkyCheck = 150,
	MaxStep = 4, -- the ground within the clearance stays within this height
	FloorBand = 12, -- and the LZ within this of the mast's own ground
	MinFromMast = 20,
	PreferDistance = 40,
	SourcePenalty = table.freeze({ Pad = 0, SupplyDrop = 10, Ring = 20 }),
	HoverPad = 6,
	HoverMax = 40,
	OutboundTurn = 35, -- degrees from the way it came in
})

CampaignConfig.Cutscene = table.freeze({
	Enabled = true, -- false: Victory 1 s after the finale, no flight
	Duration = 30,
	ServerGrace = 1,
	ClientPad = 3, -- the client gives up this long after Duration whatever happens
	Watchdog = 10, -- RoundService ends the round this long after Duration regardless
	--[[ The escape's black. Every screen in the round goes black the moment
	     the finale's last wave ends (FL_CampaignState "Cutscene"), over
	     HoldFade, and says so once it is whole (CampaignBlack); the server
	     clears the horde and brings the dead back under it once every one
	     has, BlackWait after the hold at the latest. A screen still black
	     BlackHold after it went black, with no flight to take it, lifts it
	     itself. scripts/campaign_ladder.py holds Watchdog over ServerGrace +
	     LateSeat + BlackWait, BlackHold over BlackWait + LateSeat, and
	     HoldFade under BlackWait. ]]
	HoldFade = 0.2,
	BlackWait = 1,
	BlackHold = 4,
	BringBackDead = true,
	RespawnHealth = 50,
	SeatSpacing = 3.2,
	SeatColumns = 2,
	SeatsPerColumn = 7,
	SeatOffset = 3,
	Dip = 0.6,
	Shots = table.freeze({
		table.freeze({ name = "Beacon", from = 0.6, to = 4.4 }),
		table.freeze({ name = "Sighting", from = 4.4, to = 7.6 }),
		table.freeze({ name = "Inbound", from = 7.6, to = 11.6 }),
		table.freeze({ name = "Spotted", from = 11.6, to = 15.2 }),
		table.freeze({ name = "Touchdown", from = 15.2, to = 19.0 }),
		table.freeze({ name = "Boarding", from = 19.0, to = 23.4 }),
		table.freeze({ name = "DustOff", from = 23.4, to = 25.9 }),
		table.freeze({ name = "Away", from = 25.9, to = 28.4 }),
		table.freeze({ name = "Fade", from = 28.4, to = 30.0 }),
	}),
	--[[ The opening. Beacon climbs the radio mast from BeaconStandOff studs out
	     at its foot to BeaconStandIn beside its top light, BeaconOffset to one
	     side so the light sits off-centre, the lens narrowing to BeaconFov. In
	     Sighting the lens holds on the light for SightingHold seconds, has
	     swung off it onto the helicopter by SightingPan seconds in, and closes
	     to SightingFov over SightingZoom, while the helicopter, cruising at
	     CruiseSpeed, banks SightingBank degrees through a SightingTurn-degree
	     turn that ends where the approach starts. (The hold keeps the light in
	     the shot for the first half of the swing even when a tall mast looks
	     steeply down on the helicopter.) The swing takes 1.4 s, so the lens
	     turns at most about 37 degrees a second, even from a 200-stud mast
	     onto an approach a built-up map has forced round toward it; over the
	     1.2 s it took before, that reached 44 of the 45 the eye can follow.
	     The finale is fought in night fog that thickens toward 500 studs, so
	     the whole Sighting stays within about 300 studs of the camera, even
	     from a 200-stud mast: a slow cruise through a tight turn close to the
	     approach's start, and SightingFov just narrow enough to hold the
	     helicopter at about two fifths of the screen's height.
	     scripts/cutscene_previz.py fails if the distance creeps back up. ]]
	BeaconStandOff = 18,
	BeaconStandIn = 14,
	BeaconOffset = 2,
	BeaconFov = 42,
	SightingFov = 28,
	SightingHold = 0.1,
	SightingPan = 1.5,
	SightingZoom = 2.0,
	CruiseSpeed = 60, -- studs a second: searching, not passing through
	SightingTurn = 125, -- degrees
	SightingBank = 28, -- degrees
	--[[ The way in has to suit the Sighting too. A team left away from the
	     mast, the landing zone beyond them, put the helicopter up to 345 studs
	     out from a 200-stud mast flying in from the far side; so beside a
	     Finale Beacon the preview flies in along a way whose Sighting reads
	     whenever one does (CutsceneTimeline.sightingReads): once the pilot's
	     line is up the helicopter within SightingReach studs of the camera,
	     the lens swinging no faster than SightingSwing degrees a second, the
	     light and then the helicopter in the frame through the swing, and
	     the cut into Inbound keeping it facing the same way (under Reduce
	     Motion the dips into and out of the Sighting too). Both numbers sit
	     just inside what scripts/cutscene_previz.py holds every Sighting to:
	     300 studs, and a 40.5-degree swing, a tenth inside the 45 the eye can
	     follow. A team far out from a mast as tall as 200 studs can find no
	     way in that reads at ApproachHeight: near enough for the fog, the
	     helicopter is so far below the light that the swing loses one or the
	     other from the frame. There the preview raises the whole approach,
	     and the cruise before it, to ApproachBelowTop under the top light,
	     which leaves room between the two (it reads for every team out to
	     200 studs from masts 70 to 200 tall; only the tallest need it), but
	     never higher than ApproachRaiseMax over the landing zone: a mast on
	     a hill over the team would otherwise start the approach 160-280
	     studs up, a 48-65 degree dive at up to 215 studs a second, and from
	     a raise of about 152 up the Reduce Motion framing of Inbound, looking
	     up from beside the landing zone, catches the helicopter nearly head
	     on and tips its nose to the other side of the screen from the
	     Sighting's. 140 keeps a margin under that: a 44-degree dive at most,
	     which scripts/cutscene_previz.py holds every raised approach to
	     (45). Over a top higher than ApproachRaiseMax + ApproachBelowTop
	     over the landing zone, the cruise before the approach still flies
	     at ApproachBelowTop under the light, and comes down through the
	     Sighting's turn onto the approach's start (frame.cruiseHeight), at
	     most CruiseDropMax: 100 studs over the 3.2-second turn is at the
	     steepest a 38-degree descending turn, which
	     scripts/cutscene_previz.py holds every cruise to (40), and the
	     first half of the swing, which keeps the light in the frame, finds
	     the helicopter only a little further under it than ApproachBelowTop
	     (it is eased, a seventh of the way down by then). That reads for
	     tops up to about 320 studs over the landing zone, for a team out to
	     100 studs from the mast and most out to 160, where reading ended at
	     about 240 without it. Where none reads even so, the preview flies
	     the most open way in at ApproachHeight, its cruise level with it,
	     and says so. ]]
	SightingReach = 295,
	SightingSwing = 40,
	ApproachBelowTop = 80,
	ApproachRaiseMax = 140,
	CruiseDropMax = 100,
	-- A map with no Finale Beacon gets a stand-in mast in the preview, this
	-- tall and this far from the landing zone.
	StandInMastHeight = 70,
	StandInMastDistance = 34,
	--[[ Keeping the helicopter off the radio mast. Wherever the preview puts
	     the stand-in mast, and whichever landing zone and ways in and out it
	     picks beside a Finale Beacon, the rotor hub stays MastClearance studs
	     from the mast's axis (the 19.7-stud rotor, the mast's half width and a
	     margin) whenever the helicopter is lower than the mast's top light;
	     the landing zone is LandingFromMast studs from its foot (the plan asks
	     20 at least); and a stand-in mast stands MastFromTeam studs from the
	     team and MastFromCamera from wherever a later shot's camera stands
	     still, so no shot is filmed from right beside the mast or its hut.
	     scripts/cutscene_previz.py flies the same test. ]]
	MastClearance = 24,
	LandingFromMast = 30,
	MastFromTeam = 15,
	MastFromCamera = 20,
	--[[ A landing zone straight past the radio mast from the team (its line
	     from them passing within 12 studs of the foot) is scored down by
	     LandingPast, not ruled out: Spotted, filmed from just behind the
	     team, steps round them when the mast is in its way, so this only
	     tips the choice between places otherwise about as good. More than
	     the whole lean toward the front (3), so of two places alike but for
	     that lean the one off the mast's line wins; and short of sky
	     overhead's 8 by more than that lean, so a place under something
	     (which the helicopter would come down through) never beats an open
	     one past the mast, however the two lean. One and a half of the
	     rotor's eight clear rays (3 each). ]]
	LandingPast = 4.5,
	ApproachDistance = 120, -- where the approach starts: close, for the Sighting's sake
	ApproachHeight = 85,
	HoverHeight = 26,
	LiftHeight = 40,
	--[[ The flight out. From the top of the lift it speeds up smoothly to
	     FlyOutSpeed studs a second, a helicopter's climb-out, over
	     FlyOutRamp seconds, and holds that through the fade, so the last
	     shot keeps the ground under it: about 275 studs out and 95 up as the
	     fade starts. It flies toward the point FlyOutDistance out along the
	     way out and FlyOutClimb up, which now only sets its direction (a
	     climb of about 11 degrees), not how far it gets. FlyOutSeconds is
	     the window from DustOff's start that the nose-over, the peel's bank
	     and the dust-off's zoom are timed over. It noses over to NoseDown
	     degrees as it speeds up, and back up to ClimbNoseDown over the
	     second after it reaches FlyOutSpeed, holding its speed.
	     scripts/cutscene_previz.py holds the flight to 160 studs a second
	     and, from the dust-off on, 160 studs a second per second. ]]
	FlyOutDistance = 900,
	FlyOutClimb = 220,
	FlyOutSpeed = 140,
	FlyOutRamp = 2.0,
	FlyOutSeconds = 5.0,
	NoseDown = 12, -- degrees
	ClimbNoseDown = 6, -- degrees
	--[[ The flying itself. The approach comes in nose-down and bowed into a
	     gentle arc, banking into it, and flares nose-up as it slows over the
	     spot; the dust-off lifts for LiftSeconds before it noses over and peels
	     away with a little bank. All angles in degrees. ]]
	CruiseNoseDown = 8,
	Flare = 6,
	ApproachCurve = 24, -- studs the approach bows to one side, a fifth of its length
	MaxBank = 14,
	LiftSeconds = 2.0,
	PeelBank = 10,
	SweepHold = 2.0, -- seconds into Spotted the searchlight stops hunting and holds on the team
	--[[ A lens for each of four shots, as vertical fields of view in
	     degrees, with Reduce Motion off (with it on, each still framing
	     keeps the lens it was sized on: Fov, below, but Spotted's where
	     CutsceneSpotted settles on a wider one, and the dust-off's,
	     which opens as wide as it takes to hold the whole airframe between
	     the bars from where it sits to the dip into the ride, and the run
	     out too with no ride beside the door: about 66 to 91 degrees, as
	     CutsceneTimeline's stillFraming sizes it and
	     scripts/cutscene_previz.py checks it). Inbound is long, so the helicopter
	     comes in big and fills the frame as it flares; Spotted creeps in
	     from Fov to SpottedFovEnd as the light finds the team; Touchdown is
	     a little long; the dust-off opens on DustOffFov, whoever sits in the
	     door readable as it lifts, and closes to FovFar as it leaves, which
	     only a dust-off shot held to the end reaches (no ride beside the
	     door: a model without door seats, or a cut that would cross the
	     line). The dust-off looks DustOffLookUp studs over the airframe's
	     middle, and is not smoothed by LookSmoothing, so the helicopter
	     rises into its frame: seen from behind, its tail stands tallest on
	     screen once it is up. Boarding stays on Fov, and the ride on
	     RideFov. scripts/cutscene_previz.py holds each lens within a range
	     for what it films, and the whole airframe (its rotors' blades
	     aside) between the bars through Touchdown and the dust-off, as
	     placeCamera aims and shakes the camera, on open ground with the
	     team every 15 degrees round and the way out previewFrame picks,
	     and with --wide on every way out its sweep flies (walls forcing it
	     toward the door, turning round, the camera stepped round the
	     mast). At 48 degrees, looking 6 studs up, the dust-off keeps it in
	     on all of them, where 42 lost the tail over the top bar for up to
	     a second on those ways out. ]]
	InboundFov = 44,
	SpottedFovEnd = 54,
	TouchdownFov = 54,
	DustOffFov = 48,
	DustOffLookUp = 6, -- studs over the airframe's middle that the dust-off looks (Reduce Motion off)
	FovFar = 26,
	Shake = 0.35, -- degrees of rotor-wash buffet near the ground (none under Reduce Motion or with SCREEN SHAKE off)
	Drift = 0.22, -- degrees: the slow handheld sway from Inbound to Away's start (none under Reduce Motion or with SCREEN SHAKE off)
	LookSmoothing = 0.15, -- seconds of lag on the tracking shots' look-at (not the dust-off's)
	RotorDegreesPerSecond = 1440,
	TailDegreesPerSecond = 2880,
	BlurTransparency = 0.8,
	BladeFade = 0.55, -- how see-through spinning blades go over their rotor's blur disc (no disc: kept as built)
	FoldSeconds = 0.1, -- a door sitter's outer arm (the built-in helicopter or a FL_BuiltInFit copy): how long it takes to fold in (R15), and to hide through its hop back and come back
	FoldDegrees = 75, -- how far an R15 one turns in at the shoulder, so its hand comes to rest on its thigh
	FoldDownR6 = 90, -- an R6 one, which the sit raises this far, out level, is lowered back as the sit comes in, to hang
	CabinRed = Color3.fromRGB(255, 52, 40), -- the optional Cabin Light's colour over the lift, red for night flying
	CabinRedFrom = 1.0, -- seconds after DustOff's start that the cabin light starts to turn red
	CabinRedFade = 0.8, -- seconds it takes to turn
	CabinRedBrightness = 1.3, -- its brightness once red, times the brightness it was built with
	OpenHold = 0.15, -- each screen holds full black this long after its own first frame of the cutscene
	OpenLift = 0.3, -- and then lifts that black over this long, however late it started
	WashIdle = 18, -- rotor-wash puffs a second with the skids down, through Boarding
	WashPeak = 140, -- puffs a second as it settles, easing to WashIdle once it has (parked more than 3 studs up, from the lower rate it came down to)
	WashSurge = 170, -- puffs a second as it lifts off
	WashFrom = 16, -- the height in studs below which the wash thickens as it comes down
	WashGone = 45, -- no wash with the skids higher than this, in studs
	LineFade = 0.25, -- seconds a pilot's line takes to fade out
	SwingDegrees = 7, -- how far the door sitters' legs swing in the last shot (the built-in helicopter or a FL_BuiltInFit copy, never under Reduce Motion)
	SwingHz = 0.6, -- how often they swing, in swings a second
	LookDown = 15, -- degrees the door sitters' heads tip down in the last shot
	LookOut = 10, -- and turn outboard
	SweepDegrees = 14, -- how wide it hunts at first, narrowing to nothing by SweepHold
	SweepPeriod = 1.6,
	--[[ The searchlight is on from the first shot, pointing where it was built
	     (forward and down, a landing light), so the departure reads as a light
	     going away into the dark; turned onto the team for Spotted and
	     Touchdown. SearchFind is how long the turn takes either way; by
	     SearchRelease it is back. On the way in it hunts: from the Sighting's
	     start, eased in over HuntEase, it swings HuntDegrees either way of
	     where it was built, about the airframe's own up axis, there and back
	     every HuntPeriod, and dips and rises HuntDip as it goes (twice a
	     swing, so it traces a lazy eight on the ground ahead), until it swings
	     off wherever that has it onto the team at Spotted, the hunt easing out
	     over the same SearchFind. Up to 300 studs out in the night fog the
	     helicopter itself is a dark speck: a beam swinging 60 degrees through
	     the fog is what reads. Unhurried: at its quickest, crossing the middle,
	     it turns about 55 degrees a second, and 7.2 seconds after the Sighting
	     starts (two whole swings) it is crossing the middle as Spotted begins.
	     While it hunts, its Beam reaches BeamReach studs, eased back to
	     BeamReachNear (what it always reached) over the turn onto the team:
	     from the 85 studs the approach starts at, a 140-stud beam ends in
	     mid-air short of the ground whenever it points less than 37 degrees
	     down, which is most of the hunt (33 degrees, the built 25 and the
	     cruise's nose-down 8, give or take HuntDip); at 230 it reaches the
	     ground or fades out on its way there. Its far end is BeamWidth studs
	     across at BeamReach as it is BeamWidthNear at BeamReachNear, so the
	     cone is the same, only longer, and a beam swinging past a camera close
	     by spreads over the screen no more than before. The SpotLight's own
	     range, angle and brightness never change. ]]
	SearchFind = 0.8,
	SearchRelease = 19.2, -- just after the Boarding shot starts
	HuntDegrees = 30,
	HuntPeriod = 3.6, -- seconds
	HuntDip = 6, -- degrees
	HuntEase = 1.2, -- seconds
	BeamReach = 230,
	BeamWidth = 18,
	BeamReachNear = 140,
	BeamWidthNear = 11,
	--[[ The last shot. DustOff films the lift off the landing zone from the
	     ground; at Away's start it cuts to a camera riding with the helicopter
	     just outside its open door, aft of it and a little above, looking
	     forward and down across the door's two sitters (on your own screen,
	     you, legs over the side, and the teammate beside you) with the ground
	     falling away below them, and the Fade ends on it. It is placed from
	     the model's door seats, Seat 1 and 2, each within RideDoorReach studs
	     of its Door marker: RideOut studs out from their middle the way their
	     sitters face, RideUp over the seats and RideAft back toward the tail,
	     looking toward the point RideLookOut out, RideLookUp up and
	     RideLookAhead toward the nose from that middle, from as far off as
	     the sitters, so the focus falls on them; through a RideFov lens. It
	     floats up to RideFloat studs either way for life, never under Reduce
	     Motion. Mounted on the airframe, it is steady at any frame rate, and
	     its horizon stays level as the helicopter banks. These numbers keep
	     the two sitters whole in the frame, heads (a hat on them) under the
	     letterbox and legs hanging over the side above it, 11 and 13 studs
	     off; the camera 4 studs and more from the airframe, 3 under the
	     blades and 2 under the rotor's lowest part, the frame never looking
	     up into the disc. From beside the door the helicopter faces left on
	     screen, its nose ahead past the sitters, as it does from the
	     dust-off's camera on the door's side while it leaves ahead, which
	     the way out leans it to (OutboundNose, below): there the cut keeps
	     the line. One that turned round to leave often shows the dust-off
	     its other side by the cut, nose to the right, and the cut to the door
	     would cross the line, so the ride is taken only where the cut keeps
	     it, with Reduce Motion on and off (CutsceneTimeline.rideKeepsLine);
	     elsewhere the distant shot holds to the end, as it does for a model
	     without a Door marker or those two seats, or one that would put
	     this camera in one of its parts, a rotor's sweep or over its main
	     rotor. ]]
	RideOut = 8,
	RideUp = 7,
	RideAft = 7,
	RideLookOut = 4,
	RideLookUp = 0,
	RideLookAhead = 5.5,
	RideFov = 60,
	RideFloat = 0.12,
	RideDoorReach = 6,
	--[[ The way out leans along the nose. Of the ways out with the most open
	     sky that may be flown (never over the team's heads, clear of the
	     mast), previewFrame scores each up to OutboundNose more the further
	     it lies along the nose the helicopter landed with (OutboundNose
	     times its cosine with the nose), so on open ground it lifts and
	     flies on ahead rather than turning round in the air (walls, or the
	     mast standing in the way ahead or forcing the way in from
	     elsewhere, can still turn it round), and the last shot can cut to
	     the door (CutsceneTimeline.rideKeepsLine: where that cut would flip
	     the helicopter across the screen, as turning round to leave often
	     does, the distant shot holds). Only those, and never a pull against
	     a bearing over the tail, so a way out with less sky gains nothing
	     from it either way: it never trades a ray of sky for leaving ahead.
	     Strong enough to take a way out 45 degrees off the way in, which
	     costs 2.1, over one turning round over the tail: where the way in
	     comes from a little round toward the nose from straight across the
	     landing zone from the team (the compass's eight bearings are 45
	     degrees apart), the bearing ahead at right angles to it leans toward
	     the team and is ruled out, and the next one round is 45 degrees off
	     the way in. Anything under about 2.3 would still turn some of those
	     round, and under about 2.19 all of them: on open ground, about half
	     the bearings a team can stand at. ]]
	OutboundNose = 2.5,
	AntiCollisionPeriod = 1.0,
	AntiCollisionOn = 0.15,
	Fov = 60,
	Letterbox = 0.11, -- of screen height, top and bottom, on a 16:9 screen (thicker on a narrower one, whose lens widens to show the same picture)
	ReduceMotionCut = 0.3,
	Passengers = true,
	PassengerCap = 8, -- boarders given a stand-in; any beyond fade out where they stand
	--[[ Boarding. Each boarder is a stand-in, a copy of their character (the
	     real one is hidden, never moved), that runs to the door, hops in,
	     walks to a seat and sits, then rides out with the helicopter
	     (CutsceneTimeline.boardingPlan). BoardStart is when the first reaches
	     the door; the rest follow BoardMaxInterval apart, all of them within
	     BoardSpread, each a little later if the cabin is not yet clear for
	     them, and everybody earlier at a high door, whose climb takes
	     longer. Where the last would still not be sat SitMargin before the
	     dust-off, everybody comes earlier again, as early as the helicopter
	     having landed allows, and then quicker on their feet inside (their
	     walks, turns and sits) by up to a third: a team of eight is sat by
	     23.3 at every door height up to DoorRiseMax. ]]
	BoardStart = 19.9,
	BoardSpread = 2.2,
	BoardMaxInterval = 0.45,
	BoardFade = 0.35, -- a boarder with no stand-in fades out over this instead
	RunSpeed = 18, -- studs a second, the run to the door
	RunMinSeconds = 0.6,
	RunMaxSeconds = 3.2,
	RunSprint = 26.5, -- studs a second: no run is quicker at its quickest, however long its way round...
	RunLongest = 4.5, -- ...so a long one starts sooner than RunMaxSeconds before its time, up to this
	RunWatch = 0.3, -- seconds: from RunLongest on, a run is planned every frame while it would start this near the usual window (or its body moves)
	RunFaceIn = 0.35, -- seconds: a run's facing eases onto in at the door over its last this, for the climb
	RunFromMax = 50, -- a stand-in starts no further than this from where it hops in
	HopSeconds = 0.45, -- a hop up of HopRise studs; a higher one takes longer, as a jump does
	StepSpeed = 9, -- studs a second, walking inside the cabin
	SitSeconds = 0.35,
	LateSeat = 1.5, -- a character arriving later than this is seated but not faded
	--[[ The gun. A stand-in copied with a gun in its hands (every teammate's
	     has a torch) runs holding it up, as the real character does, and puts
	     it away StowAhead before its run ends at the door: the hold clip
	     blends out and the gun fades out over StowFade, its torch dimming
	     with it, and then it is gone, before anything of it could meet the
	     door's edges, the cabin or anybody inside. Sooner where it would
	     meet anybody on the way, the airframe or a prop the runs go round:
	     every StowStep from the run's start, it is put away there and then
	     if it would meet one StowLook later (or sooner, as the run starts),
	     so it has faded before it gets there; a gun already in somebody as
	     the run starts (as it was in play) goes at once. A real character's
	     own gun is never touched. ]]
	StowAhead = 0.55,
	StowFade = 0.2,
	StowStep = 0.05,
	StowLook = 0.3,
	--[[ The climb in. A hop rises first and moves in after, so the feet are
	     over the sill before they cross the hull, the body leaning HopDuck
	     degrees in from the hips (HopDuckPivot over the feet) to pass under
	     the door's top, its arms down. No hop climbs more than HopMaxRise
	     (an avatar's own jump reaches 7.2): a door higher than that is
	     climbed in two, a jump to hang by the hands from its floor (HangReach
	     over the root, HangIn nearer the hull than the take-off), a HopPause
	     beat, and the hop in from there. Through that jump the arms swing up
	     at the sides (a door seat's sitter, facing out, swings them up in
	     front of it), and at the hang they lean ReachTilt degrees toward the
	     hull, the hands reaching for the floor's edge; they come back down
	     the way they went up as the hop in rises, before it moves in. The
	     hang is barely nearer the hull than the take-off, and the lean no
	     more than 12 degrees, so that the raised arms clear the door's
	     edges, which the previz checks for an R6 avatar's arms and an R15
	     one's, anywhere within 10 degrees of where they are set (at 15
	     degrees of lean the R6 hand goes into the Sliding Door). A hop
	     leaves HopTakeOff outside the Door marker and lands HopLandIn inside
	     it. The two door seats' sitters turn round on the ground first,
	     DoorTurnOut further out than that, where their arms swing clear of
	     the hull, stepping back to it as the turn ends (TurnSeconds, and the
	     step at StepSpeed), and hop back up onto their seats. ]]
	HopRise = 3.5,
	HopMaxRise = 6.5,
	HopArc = 0.35, -- studs the feet pass over the straight line up
	HopDuck = 32,
	HopDuckPivot = 1,
	HopTakeOff = 0.5,
	HopLandIn = 2.2,
	HangReach = 2.6,
	HangIn = 0.1,
	HopPause = 0.05,
	ReachTilt = 12,
	TurnSeconds = 0.25,
	DoorTurnOut = 0.75,
	--[[ The most the cabin floor may stand over the ground at the door: the
	     boarding is timed for no more (a team of eight is sat by 23.3 at
	     10). CutsceneController keeps the ground it finds there within it,
	     short of what a climb could reach (CutsceneTimeline.climbReach,
	     12.1), which the dust-off at 23.4 leaves no time for. ]]
	DoorRiseMax = 10,
	SitMargin = 0.1, -- the last is sat this long before the dust-off, or everybody comes earlier
	--[[ Inside. Two ways in, DoorLane either side of the door's middle
	     outside, each boarder taking the one on their place's side, no two
	     hopping in within HopStagger of each other; each hop is across onto
	     DoorLaneIn as it rises, before it moves in, so the arms pass inside
	     the door's edges. Each walks down the cabin before turning off to
	     their seat, turns round StandOff in front of it (no nearer the
	     cabin's far side than TurnRoom, its front than FrontRoom or its door
	     side than SideRoom, where a turning arm would reach a wall, nor
	     nearer another sitter's shins than KneeRoom) and sits back onto it.
	     Past the six seats, the seventh and eighth of a team stand in the
	     aisle, one behind the other on the two ways in, facing in the way
	     they walked (no turn), holding on. ]]
	DoorLane = 1.1,
	DoorLaneIn = 0.675,
	HopStagger = 0.25,
	StandOff = 2.0,
	TurnRoom = 2.55,
	FrontRoom = 1.94,
	SideRoom = 1.97,
	KneeRoom = 1.1,
	--[[ The run: one way, worked out with every clearance at once
	     (CutsceneTimeline.routeRun). Round the airframe's footprint, FootClear
	     out from it (from a start inside that, out by the nearest side
	     first), and the radio mast's foot, MastRunClear out from the parts
	     of it a running body would meet (or from MastRunRadius round its axis
	     where those are not known; a run that starts nearer comes no nearer
	     than it starts), and the props on the way (Obstacle* below), by
	     their corners where they are in the way; its last ApproachRun studs
	     square to the door, or as few as ApproachMin where a teammate still
	     waits by them or a prop comes within ObstacleClear of them; bent to
	     pass LensBend from the Boarding camera where it would pass nearer
	     than LensClear, PassBend from a teammate still standing where they
	     were where nearer than PassClear, and where it would come within
	     RunRoom of a run already under way, RunBend from where that run is
	     then (RunClear), round the keep-outs' corners too; of the ways tried,
	     the one that passes nearest anybody is weighed worst. ]]
	ApproachRun = 3,
	ApproachMin = 1,
	LensClear = 3,
	LensBend = 4,
	PassClear = 2.4,
	PassBend = 2.8,
	FootClear = 2,
	MastRunClear = 2,
	MastRunRadius = 1,
	RunRoom = 2.2,
	RunClear = 2.4,
	RunBend = 2.8,
	--[[ Props on the way (the controller's planRun): each leg of a run but
	     the square approach is swept for what a body would run into, at a
	     knee (ObstacleKnee) and at a chest (ObstacleChest) over the ground,
	     ObstacleWidth across, and along its middle (which sees a prop right
	     beside where the run starts). A part met there whose top stands
	     more than ObstacleStep over the floor just short of it (a step a run
	     cannot take; anything lower it steps up onto) is kept ObstacleClear
	     round, its box seen from above, its corners cut, and the way found
	     again: no more than ObstacleMax of them for one run, and none wider
	     than ObstacleSpan across (the ground or a building, not a prop). ]]
	ObstacleClear = 1.5,
	ObstacleStep = 2,
	ObstacleKnee = 1.5,
	ObstacleChest = 3.5,
	ObstacleWidth = 2.5,
	ObstacleMax = 4,
	ObstacleSpan = 60,
	PilotSighting = "I SEE YOUR SIGNAL — INBOUND!",
	PilotSpotted = "THERE YOU ARE — COMING DOWN!",
	PilotBoarding = "EVERYBODY IN!",
	PilotDustOff = "HOLD ON TO SOMETHING.",
})

CampaignConfig.Events = table.freeze({
	Enabled = true, -- false: no random events in Campaign at all
	ClockCap = 725, -- just under the smallest maxTime in EventConfig
})

CampaignConfig.Join = table.freeze({
	--[[ true: other servers send newcomers into a Campaign round until the
	     finale unlocks (every light tower lit; MatchmakingService's
	     acceptsJoinInProgress), and false, after that too. Only what this
	     server advertises: a player who is already in it can join the round
	     for as long as there is a way onto the team (RoundService.hasWayIn). ]]
	UntilFinale = true,
	--[[ Whoever is let into a running round joins the team at its next
	     breather, or as the finale's next wave starts (RoundService's
	     _dropInWaiting). false: they watch it to the end, unless they were in
	     before the first wave. ]]
	DropInAtBreather = true,
})

--[[
	RADIO again, for a team that is getting nowhere (CampaignService's stepNudge): what a light
	tower needs is said once as it unlocks, in the second a wave begins, and a team that missed
	it would fight waves for the rest of the round. A line whose thing has an orange circle
	round it ends on Circle, and on Close where there was no room for one.
]]
CampaignConfig.Nudge = table.freeze({
	First = 45, -- seconds with nothing done before the first reminder...
	Every = 60, -- ...and between that and the next
	Most = 3, -- then it is left alone until something moves
	Quiet = 8, -- not this soon after the round last said anything, the line a wave starts with included
	Circle = " Look in the orange circle.",
	Close = " It's right by the tower.",
	Lines = table.freeze({
		["Fuse:Find"] = "Light tower %d won't start without its fuse.",
		["Fuse:Carry"] = "The fuse goes in light tower %d. Get it there.",
		["Fuse:Connect"] = "The fuse is in light tower %d. Turn the wires in the box to connect it.",
		["Fuel:Find"] = "Light tower %d's generator is dry. It needs fuel.",
		["Fuel:Carry"] = "You've got the fuel. Pour it in at light tower %d.",
		["Key:Hunt"] = "One of them has the key to light tower %d. It's over his head. Kill him.",
		["Key:Find"] = "The key to light tower %d is on the ground. Pick it up.",
		["Key:Carry"] = "You've got the key. Unlock the box at light tower %d.",
		["Code:Find"] = "The code for light tower %d is on a note.",
		["Code:Half"] = "You've got half the code for light tower %d. The other half is on another note.",
		["Code:Enter"] = "You've got the code. Type it in at light tower %d.",
		["Switches:Find"] = "The switch order for light tower %d is on a tag.",
		["Switches:Throw"] = "You know the order. Set the switches at light tower %d.",
		Panel = "Light tower %d still needs its wires fixed. It's the box on its side.",
		Echo = "Light tower %d has no signal. Do what the lights on its box do.",
		Dial = "Light tower %d is off the air. Turn the knob on its box to a clean wave.",
		Crank = "Light tower %d's engine is off. Pull the cord on its box.",
		Fix = "Light tower %d needs fixing first. It's the box on its side.", -- a step with no line of its own
		Ring = "Light tower %d is ready. Stand in the white circle, all of you.",
		Back = "Light tower %d isn't lit yet. Get back in the circle.",
		Blocked = "There are zombies in light tower %d's circle. Kill them, or it won't light.",
		Mast = "The radio mast has power. Get to it and switch it on.",
		Signal = "Go back to light tower %d and switch on the signal.",
		SignalStart = "Go back to where you started and switch on the signal.",
	}),
})

--[[
	The guide: the one next thing to do, in words a first-timer knows (UI/CampaignGuide).
	The card, the sign over the thing itself, the light towers' boards and what stands under
	the prompt all use these, and RADIO's reminders the same words, so no two of them name a
	thing differently. A sentence is at most about 26 letters and is read at a glance; the
	line under it says where or why. No jargon: a circle and not a ring, a box and not a
	junction box, set and not throw (THROW is a button of its own). %d is the light tower's
	number; %s is a teammate's name, the code, the order or a key.
]]
CampaignConfig.Guide = table.freeze({
	-- On the keypad and the switches themselves, and under the prompt at their box.
	PadKnown = "THE NOTE SAYS %s",
	PadUnknown = "THE CODE IS ON A NOTE. FIND IT FIRST.",
	SwitchKnown = "SET THEM: %s",
	SwitchUnknown = "THE ORDER IS ON A TAG. FIND IT FIRST.",
	-- One page at the ready gate, once (UI/BriefController).
	Brief = table.freeze({
		Title = "TONIGHT'S JOB",
		Rows = table.freeze({
			table.freeze({ picture = "LightTower", say = "LIGHT THE TOWERS", why = "FOLLOW THE ORANGE MARK" }),
			table.freeze({
				picture = "Mast",
				say = "SWITCH ON THE RADIO MAST",
				why = "WHEN EVERY TOWER IS LIT",
			}),
			table.freeze({ picture = "Team", say = "HOLD OUT", why = "STAY ALIVE. STAY TOGETHER." }),
		}),
	}),
	Reach = 6, -- studs from a thing that is "there": the sign is a mark on it and says no distance
	ThingAt = 24, -- from this near the thing in a circle, the sign leaves the circle's middle for it
	SwitchAt = 30, -- from this near the mast's switch, SWITCH ON instead of GO
	HoldAt = 40, -- in the finale the sign is over the mast for whoever is further from it than this
	NameChars = 14, -- a longer name is cut to this many letters, the last an ellipsis

	-- To a light tower, and at one that has no power yet.
	TowerGo = "GO TO LIGHT TOWER %d",
	TowerLook = "THE ORANGE TRAILER WITH THE LAMPS ON TOP",
	TowerWait = "WAIT HERE",
	TowerFirst = "LIGHT TOWER %d GETS POWER WITH WAVE 1",
	TowerSoon = "LIGHT TOWER %d GETS POWER IN A MOMENT",
	-- The fuse.
	FuseFind = "FIND THE FUSE",
	InCircle = "IT'S IN THE ORANGE CIRCLE",
	ByTower = "IT'S RIGHT BY THE TOWER", -- no room for a circle: the thing stands beside its box
	FuseFit = "PUT THE FUSE IN THE TOWER",
	BoxFuse = "THE BOX THAT SAYS NO FUSE",
	FuseHeld = "%s HAS THE FUSE", -- under the prompt at the box; on the card it is a job:
	FuseCover = "COVER %s TO THE TOWER",
	FuseCoverSub = "THEY HAVE THE FUSE",
	FuseConnect = "CONNECT THE FUSE",
	BoxConnect = "TURN THE WIRES IN THE BOX",
	FuseGuard = "COVER %s AT THE TOWER",
	FuseGuardSub = "THEY ARE CONNECTING THE FUSE",
	Somebody = "YOUR FRIEND", -- for the moment before the game knows who
	-- The fuel: how many cans are in it, of how many, is on the box as well.
	FuelFind = "FIND THE FUEL",
	FuelMore = "FIND THE NEXT CAN",
	FuelCount = "CANS %d / %d. LOOK IN THE CIRCLE",
	FuelPour = "POUR IT IN AT THE TOWER",
	FuelPourSub = "THE BOX THAT SAYS CANS %d / %d",
	FuelHeld = "%s HAS A CAN", -- under the prompt at the box
	FuelCoverSub = "THEY HAVE THE FUEL",
	-- The key, and who has it.
	KeyHunt = "KILL THE ONE WITH THE KEY",
	KeyHuntSub = "HE HAS A KEY OVER HIS HEAD",
	KeyFind = "PICK UP THE KEY",
	KeyUse = "UNLOCK THE BOX AT THE TOWER",
	BoxKey = "THE BOX THAT SAYS NEEDS KEY",
	KeyHeld = "%s HAS THE KEY",
	KeyCoverSub = "THEY HAVE THE KEY",
	KeyOn = "A ZOMBIE HAS IT. KEY OVER HIS HEAD",
	-- The code.
	CodeFind = "FIND THE NOTE WITH THE CODE",
	CodeHalf = "HALF THE CODE, FIND THE OTHER HALF",
	CodeHalfSub = "YOU HAVE %s",
	CodeType = "TYPE %s AT THE TOWER",
	BoxCode = "THE BOX THAT SAYS LOCKED",
	-- The switches, whose order is the line under the sentence.
	SwitchFind = "FIND THE TAG WITH THE COLORS",
	SwitchSet = "SET THE SWITCHES IN THIS ORDER",
	-- The boards, by what is wrong; and anything else a light tower may ever ask for first.
	PanelFix = "FIX THE WIRES AT THE TOWER",
	BoxPanel = "THE BOX THAT SAYS WIRING FAULT",
	EchoFix = "REPEAT THE SIGNAL",
	BoxEcho = "THE BOX THAT SAYS NO SIGNAL",
	DialFix = "TUNE THE SIGNAL",
	BoxDial = "THE BOX THAT SAYS OFF THE AIR",
	CrankFix = "START THE GENERATOR",
	BoxCrank = "THE BOX THAT SAYS ENGINE OFF",
	TowerFix = "FIX LIGHT TOWER %d",
	BoxAny = "THE BOX ON ITS SIDE",
	-- Its circle.
	RingStand = "STAND IN THE WHITE CIRCLE",
	RingFaster = "MORE PEOPLE IN IT, FASTER LIGHT",
	RingAlone = "STAY IN IT UNTIL THE LAMPS COME ON",
	RingStay = "STAY IN THE CIRCLE",
	RingHelp = "GO AND HELP AT THE TOWER",
	RingMate = "%s IS IN THE CIRCLE",
	RingBack = "GO BACK TO THE CIRCLE",
	RingKept = "IT STAYS AT %d%% UNTIL SOMEBODY IS IN IT",
	RingClear = "KILL THE ZOMBIES IN THE CIRCLE",
	RingClearSub = "THEY STOP THE LIGHT",
	RingAgain = "LIGHT TOWER %d WENT OUT. LIGHT IT AGAIN",
	-- The radio mast; on a map without one, the last light tower or a switch at the start.
	MastGo = "GO TO THE RADIO MAST",
	MastGoSub = "THE TALL ONE WITH THE RED LIGHTS",
	MastHold = "SWITCH ON THE RADIO MAST",
	MastHoldSub = "HOLD %s ON THE SWITCH",
	SignalGo = "GO BACK TO LIGHT TOWER %d",
	StartGo = "GO BACK TO THE START",
	SignalGoSub = "THE SWITCH FOR THE SIGNAL IS THERE",
	SignalHold = "SWITCH ON THE SIGNAL",
	-- The finale, and a map with no room for a light tower.
	FinaleMast = "HOLD THE RADIO MAST",
	FinaleTower = "HOLD LIGHT TOWER %d",
	FinaleHold = "HOLD OUT",
	FinaleSub = "STAY TOGETHER UNTIL THE CLOCK RUNS OUT",
	WaveHold = "HOLD OUT UNTIL WAVE %d",
	WaveMast = "THEN THE RADIO MAST GETS POWER",
	WaveSignal = "THEN THE SWITCH AT THE START GETS POWER",
	-- The Backrooms' exit door, once it is open (WayOutWords; no other map has one).
	DoorGo = "GET TO THE DOOR",
	DoorGoSub = "IT'S OPEN",
	DoorWait = "WAIT AT THE DOOR",
	DoorWaitSub = "YOU LEAVE WHEN EVERYBODY IS HERE",
	-- In red, in place of the line under the sentence, while it is so.
	UnderAttack = "LIGHT TOWER %d IS UNDER ATTACK",
	WentOut = "LIGHT TOWER %d WENT OUT",
	-- What the sign over the thing says.
	MarkTower = "LIGHT TOWER %d",
	MarkFuse = "FUSE",
	MarkFuseHere = "FUSE GOES HERE",
	MarkConnect = "CONNECT IT HERE",
	MarkCan = "FUEL",
	MarkCanHere = "POUR IT IN HERE",
	MarkKey = "KEY",
	MarkKeyHere = "KEY GOES HERE",
	MarkHalf = "TORN NOTE",
	MarkEcho = "REPEAT IT HERE",
	MarkDial = "TUNE IT HERE",
	MarkCrank = "START IT HERE",
	MarkNote = "CODE NOTE",
	MarkCodeHere = "TYPE IT HERE",
	MarkTag = "SWITCH TAG",
	MarkSwitchHere = "SET THEM HERE",
	MarkFixHere = "FIX IT HERE",
	MarkMast = "RADIO MAST",
	MarkSwitch = "SWITCH",
})

CampaignConfig.Hud = table.freeze({
	Refresh = 0.25,
	StampSeconds = 2.4, -- how long a moment (LIGHT TOWER 1 LIT) stands on the card
	StampWait = 4, -- and how long it waits, at most, for a wave's card to be out of the way
})

CampaignConfig.Copy = table.freeze({
	ModeTitle = "CAMPAIGN",
	-- What the mode is, on its card in the main menu.
	ModeLine = "Work together. Light the towers. Escape in a helicopter.",
	-- And what to do in it, under the title of its first film (Effects/IntroController).
	FilmLine = "Light the towers. Power the mast. Get out.",
	-- The main menu's lobby panel, under the big wave number, while a Campaign round runs.
	LobbyTowers = "WAVE · LIGHT TOWERS %d/%d",
	LobbyFinale = "WAVE · THE FINALE",
	Radio = "RADIO",
	Pilot = "PILOT",

	PrepSay = "The light towers up the road are dark. Get them lit and the radio mast gets power.",
	ClausePrep = "go to light tower 1",
	ClauseTower = "stand in the white circle at light tower %d",
	ClauseMast = "switch on the radio mast",
	ClauseSignal = "switch on the signal at light tower %d",
	ClauseSignalStart = "switch on the signal", -- a map with no light tower to name either
	ClauseFinaleMast = "hold the radio mast — chopper inbound",
	ClauseFinaleSignal = "hold light tower %d — chopper inbound",
	ClauseCutscene = "get to the chopper",

	SayUnlock = "Light tower %d's got power. Stand in the white circle to light it.",
	SayKindle = "That thing's loud. They'll hear it!",
	SayLit = "Light tower %d is lit. We can regroup there.",
	SayThreat = "The %s is on light tower %d!",
	SayBlown = "We lost light tower %d. The dark's spreading!",
	SayRelit = "Light tower %d is back on.",
	SayAllLit = "That's every light tower. Power's flowing to the radio mast. Get to it and switch it on.",
	SayAllLitSignal = "That's every light tower. Go back to light tower %d and switch on the signal.",
	SayPowerOn = "The mast is live! Chopper's two and a half minutes out. Hold them off!",
	SaySignalOn = "Signal's out! Chopper's two and a half minutes out. Hold them off!",
	SayChopperClose = "Chopper's a minute out!",
	SayLastCall = "Chopper's here. Hold on!",
	SayNoSites = "There's no room for light towers here. The radio mast gets power on wave %d.",
	-- The same with no radio mast either (F9): the switch box at the start sends the signal.
	SayNoSitesSignal = "There's no room for light towers here. The signal switch at the start gets power on wave %d.",
	VictoryLine = "You made it out.",
	VictorySay = "Chopper's away. We made it.",

	ResultTitle = "YOU MADE IT OUT",
	ResultTowers = "LIGHT TOWERS %d/%d — %s", -- lit, of how many, and the clock
	PosterEscaped = "ESCAPED",
	PosterVerdictWin = "LIGHT TOWERS %d/%d. THE CHOPPER GOT YOU OUT.",
	PosterVerdictLoss = "THE DARK TOOK YOU ON WAVE %d. LIGHT TOWERS %d/%d.",
	PosterVerdictFinale = "THE DARK TOOK YOU AT THE MAST. LIGHT TOWERS %d/%d.",
	PosterVerdictWally = "LIGHT TOWERS %d/%d. YOU AND WALLY GOT OUT.",
	-- For somebody who watched it go: they were not on it.
	PosterVerdictWatched = "LIGHT TOWERS %d/%d. THE CHOPPER GOT THEM OUT.",
	-- The same on a map with no room for light towers (F9), with no count to give.
	PosterVerdictWinNoTowers = "THE CHOPPER GOT YOU OUT.",
	PosterVerdictLossNoTowers = "THE DARK TOOK YOU ON WAVE %d.",
	PosterVerdictFinaleNoTowers = "THE DARK TOOK YOU AT THE MAST.",
	PosterVerdictWallyNoTowers = "YOU AND WALLY GOT OUT.",
	PosterVerdictWatchedNoTowers = "THE CHOPPER GOT THEM OUT.",
	-- A finale lost with no radio mast in it (a light tower or the start sent the signal), never AT THE MAST.
	PosterVerdictFinaleSignal = "THE DARK TOOK YOU BEFORE THE CHOPPER CAME. LIGHT TOWERS %d/%d.",
	PosterVerdictFinaleSignalNoTowers = "THE DARK TOOK YOU BEFORE THE CHOPPER CAME.",
	PosterReached = "REACHED   WAVE %d",

	-- The card's row of light towers, over what the guide says (Guide).
	HudTowers = "LIGHT TOWERS",
	HudNoSites = "NO ROOM FOR LIGHT TOWERS",
	-- The moments it stamps over its sentence.
	StampLit = "LIGHT TOWER %d LIT",
	StampToGo = "LIGHT TOWER %d LIT, %d TO GO",
	StampAllLit = "EVERY LIGHT TOWER IS LIT",
	StampLost = "LIGHT TOWER %d WENT OUT",
	StampPower = "THE RADIO MAST HAS POWER",
	StampPowerSignal = "THE SIGNAL HAS POWER", -- a map with no radio mast
	StampLive = "THE RADIO MAST IS ON",
	StampSignal = "THE SIGNAL IS ON",
	StampChopper = "CHOPPER ONE MINUTE OUT",
	PromptVerb = "POWER ON", -- the verb's name; PromptController's VERB prints it SWITCH ON
	PromptMast = "RADIO MAST",
	PromptSignal = "SIGNAL",
	ArrowTower = "LIGHT TOWER %d",
	ArrowMast = "RADIO MAST",
	WaveLabel = "WAVE %d",
	FinaleLabel = "FINALE %d/3",
	-- The spectate card's promise to a late arrival, in Classic too, while it
	-- has no time to give (SpectateController's lateHint).
	DropInHint = "YOU JOIN AT THE NEXT BREATHER",

	-- The light towers' puzzles (TowerPuzzles). RADIO, in place of SayUnlock, as
	-- a tower with one unlocks; SayUnlock follows once it is solved.
	SayFuse = "Light tower %d is missing its fuse. There's a spare close by. Find it.",
	SayCode = "Light tower %d's box is locked. Somebody left the code on a note close by. Find it.",
	SaySwitches = "Light tower %d's switches go in a set order. It's on a tag close by. Find it.",
	SayPanel = "Light tower %d's wires are shot. Fix them in the box on its side.",
	SayCodeHalves = "Light tower %d's box is locked, and the note with the code is torn in two. Find both halves.",
	SayFuel = "Light tower %d's generator is dry. There's fuel close by. Bring it back and pour it in.",
	SayKey = "Light tower %d's box is locked, and one of them has the key. Kill him and take it.",
	SayEcho = "Light tower %d lost its signal. The box plays it for you. Play it back.",
	SayDial = "Light tower %d is off the air. Tune it in at the box on its side.",
	SayCrank = "Light tower %d's generator won't start. Pull the cord at the box on its side.",
	-- Said by the player who took the fuse, or who first read the note or the tag.
	SayGotFuse = "Got the fuse.",
	SayFuseIn = "The fuse is in! Now connect it.", -- by the player who fitted it
	SayGotCan = "Got a can of fuel.",
	SayPoured = "That's one in. It needs more.",
	SayKeyOut = "He had the key! It's on the ground.", -- by whoever killed him
	SayGotKey = "Got the key.",
	SayReadHalf = "Half the code's on this one: %s.",
	SayReadCode = "The code's %s.",
	SayReadOrder = "Switch order: %s.",
	-- The objective while the tower is sealed, in place of ClauseTower.
	ClauseFuse = "put the fuse in light tower %d",
	ClauseConnect = "connect the fuse in light tower %d",
	ClauseCode = "type the code at light tower %d",
	ClauseSwitches = "set light tower %d's switches",
	ClausePanel = "fix the wires at light tower %d",
	ClauseFuel = "put fuel in light tower %d",
	ClauseKey = "find the key to light tower %d",
	ClauseEcho = "repeat the signal at light tower %d",
	ClauseDial = "tune the signal at light tower %d",
	ClauseCrank = "start light tower %d's generator",
	StampReady = "LIGHT TOWER %d READY",
	StampFuseDropped = "THE FUSE IS DOWN",
	StampCanDropped = "THE FUEL IS DOWN",
	StampKeyDropped = "THE KEY IS DOWN",
	StampFuseIn = "THE FUSE IS IN",
	StampCleanFuse = "CLEAN JOB! +%s EACH, %s CHARGED", -- the bonus, for the whole team ("$50", "30%")
	-- The team arrow while it points at an amber circle; ArrowTower again after.
	ArrowFuse = "FUSE",
	ArrowConnect = "CONNECT THE FUSE",
	ArrowCan = "FUEL",
	ArrowKey = "KEY",
	ArrowNote = "CODE NOTE",
	ArrowTag = "SWITCH TAG",
	PromptNoFuse = "A FUSE", -- NEEDS A FUSE at the junction box, for anybody who has none
	PromptFuse = "FUSE", -- TAKE FUSE, and PUT IN THE FUSE at the junction box
	PromptConnect = "THE FUSE", -- CONNECT THE FUSE at the junction box, once it is in
	PromptNoCan = "FUEL", -- NEEDS FUEL, and so on, as the fuse's
	PromptCan = "FUEL", -- TAKE FUEL, and POUR IN THE FUEL
	PromptNoKey = "A KEY",
	PromptKey = "KEY", -- TAKE KEY, and PUT IN THE KEY
	-- The keypad, and the switch and generator panels, opened at the junction box.
	-- The tower boards' titles share PanelTitle's dot (a dash ran PanelTitle into CLOSE), so
	-- light towers 2 to 5 read alike.
	PadHeading = "LIGHT TOWER %d · PANEL",
	SwitchTitle = "LIGHT TOWER %d · SWITCHES",
	-- %s: GeneratorConfig.Presentation's title for the panel. A dot, not a dash: with the dash
	-- LOOM SPLICE, BUS VOLTAGE and PHASE ALIGN ran into CLOSE on the 500-px board.
	PanelTitle = "LIGHT TOWER %d · %s",
	--[[ The fuse's board. Its title is all it has to say; the line under it is how
	     a tile is turned, by what the player is holding. ]]
	FuseTitle = "CONNECT THE FUSE",
	FuseTouch = "TAP A TILE TO TURN IT. REACH THE LAMP.",
	FuseMouse = "CLICK A TILE TO TURN IT. REACH THE LAMP.",
	FusePad = "A TURNS A TILE. REACH THE LAMP.",
	FuseMouseBack = "RIGHT CLICK TURNS IT BACK",
	FusePadBack = "X TURNS IT BACK",
	FuseBonus = "BONUS %s", -- over a light for every turn a clean job has left; %s is the money
	FuseLabel = "FUSE",
	LampLabel = "LAMP",
	-- The junction box's screen.
	BoxNoFuse = "NO FUSE",
	BoxConnect = "CONNECT IT", -- the fuse is in, its wires are not
	BoxLocked = "LOCKED",
	BoxSwitches = "SWITCH FAULT",
	BoxWiring = "WIRING FAULT",
	BoxFuel = "CANS %d / %d",
	BoxKey = "NEEDS KEY",
	BoxEcho = "NO SIGNAL",
	BoxDial = "OFF THE AIR",
	BoxCrank = "ENGINE OFF",
	BoxReady = "READY",
	BoxLit = "LIT", -- in its place for as long as the tower is
	-- What the server answers a press with; a refused TAKE, FIT or OPEN (out of reach) also comes as a Notice.
	ReplyStepUp = "STEP UP TO IT",
	ReplyWait = "WAIT",
	ReplyLocked = "PANEL LOCKED",
	ReplyWrongCode = "WRONG CODE",
	ReplyUnlocked = "PANEL UNLOCKED",
	ReplyWrongOrder = "WRONG ORDER. START AGAIN",
	ReplySwitchesSet = "SWITCHES SET",
	ReplyFault = "FAULT — TRY AGAIN",
	ReplyFixed = "WIRING FIXED",
	ReplyEcho = "SIGNAL SENT",
	ReplyDial = "ON THE AIR",
	ReplyCrank = "IT'S RUNNING",
	ReplyConnected = "CONNECTED",
	ReplyClean = "CONNECTED. CLEAN JOB!",
	ReplyGap = "NOT CONNECTED YET",
	ReplyDone = "ALREADY DONE",
	ReplyFuseTaken = "SOMEBODY ALREADY HAS THE FUSE",
	ReplyNoFuse = "YOU'RE NOT CARRYING THE FUSE",
	ReplyPutDown = "YOU PUT THE FUSE DOWN",
	ReplyCanTaken = "SOMEBODY ALREADY HAS THAT CAN",
	ReplyHandsFull = "YOU CAN CARRY ONE AT A TIME",
	ReplyCanDown = "YOU PUT THE CAN DOWN",
	ReplyFueled = "IT HAS FUEL",
	ReplyKeyTaken = "SOMEBODY ALREADY HAS THE KEY",
	ReplyNoKey = "YOU'RE NOT CARRYING THE KEY",
	ReplyKeyDown = "YOU PUT THE KEY DOWN",
})

--[[
	What is said on a FIND THE WAY OUT map (MapConfig.wayOut, the Backrooms) in place of the words
	above, by the same names. There is no light tower, no radio mast and no helicopter in there: a
	work light is LIGHT n, the switch is the EXIT DOOR's, and an orange cable on the floor goes from
	one to the next. A name that is not here says there what it says everywhere.
	scripts/campaign_puzzles.py holds each to the fields and about the length of the line it stands for.
]]
CampaignConfig.WayOutWords = table.freeze({
	Copy = table.freeze({
		LobbyTowers = "WAVE · LIGHTS %d/%d",
		PrepSay = "The lights are out, and there's a door that needs the power. Follow the orange cable.",
		ClausePrep = "go to light 1",
		ClauseTower = "stand in the white circle at light %d",
		ClauseMast = "switch on the exit door",
		ClauseSignal = "switch on the signal at light %d",
		ClauseFinaleMast = "hold the exit door",
		ClauseFinaleSignal = "hold light %d",
		ClauseCutscene = "get out",
		ClauseFuse = "put the fuse in light %d",
		ClauseConnect = "connect the fuse in light %d",
		ClauseCode = "type the code at light %d",
		ClauseSwitches = "set light %d's switches",
		ClausePanel = "fix the wires at light %d",
		ClauseFuel = "put fuel in light %d",
		ClauseKey = "find the key to light %d",
		ClauseEcho = "repeat the signal at light %d",
		ClauseDial = "tune the signal at light %d",
		ClauseCrank = "start light %d's generator",

		SayUnlock = "Light %d's got power. Stand in the white circle to turn it on.",
		SayLit = "Light %d is on. We can regroup there.",
		SayThreat = "The %s is on light %d!",
		SayBlown = "We lost light %d. The dark's spreading!",
		SayRelit = "Light %d is back on.",
		SayAllLit = "That's every light. The exit door's got power. Follow the cable and switch it on.",
		SayAllLitSignal = "That's every light. Go back to light %d and switch on the signal.",
		SayPowerOn = "The door's starting up. It needs two and a half minutes. Hold them off!",
		SaySignalOn = "Signal's out! Two and a half minutes. Hold them off!",
		SayChopperClose = "One minute and that door opens!",
		SayLastCall = "The door's open! Everybody out!",
		SayNoSites = "There's no room for lights here. The exit door gets power on wave %d.",
		SayNoSitesSignal = "There's no room for lights here. The switch at the start gets power on wave %d.",
		SayFuse = "Light %d is missing its fuse. There's a spare close by. Find it.",
		SayCode = "Light %d's box is locked. Somebody left the code on a note close by. Find it.",
		SaySwitches = "Light %d's switches go in a set order. It's on a tag close by. Find it.",
		SayPanel = "Light %d's wires are shot. Fix them in the box on its stand.",
		SayCodeHalves = "Light %d's box is locked, and the note with the code is torn in two. Find both halves.",
		SayFuel = "Light %d's generator is dry. There's fuel close by. Bring it back and pour it in.",
		SayKey = "Light %d's box is locked, and one of them has the key. Kill him and take it.",
		SayEcho = "Light %d lost its signal. The box plays it for you. Play it back.",
		SayDial = "Light %d is off the air. Tune it in at the box on its stand.",
		SayCrank = "Light %d's generator won't start. Pull the cord at the box on its stand.",
		VictorySay = "We're out. We made it.",

		ResultTowers = "LIGHTS %d/%d — %s",
		PosterVerdictWin = "LIGHTS %d/%d. YOU FOUND THE WAY OUT.",
		PosterVerdictWally = "LIGHTS %d/%d. YOU AND WALLY GOT OUT.",
		PosterVerdictWatched = "LIGHTS %d/%d. THEY FOUND THE WAY OUT.",
		PosterVerdictLoss = "THE DARK TOOK YOU ON WAVE %d. LIGHTS %d/%d.",
		PosterVerdictFinale = "THE DARK TOOK YOU AT THE DOOR. LIGHTS %d/%d.",
		PosterVerdictFinaleSignal = "THE DARK TOOK YOU BEFORE YOU GOT OUT. LIGHTS %d/%d.",
		PosterVerdictWinNoTowers = "YOU FOUND THE WAY OUT.",
		PosterVerdictWatchedNoTowers = "THEY FOUND THE WAY OUT.",
		PosterVerdictFinaleNoTowers = "THE DARK TOOK YOU AT THE DOOR.",
		PosterVerdictFinaleSignalNoTowers = "THE DARK TOOK YOU BEFORE YOU GOT OUT.",

		HudTowers = "LIGHTS",
		HudNoSites = "NO ROOM FOR LIGHTS",
		StampLit = "LIGHT %d IS ON",
		StampToGo = "LIGHT %d IS ON, %d TO GO",
		StampAllLit = "EVERY LIGHT IS ON",
		StampLost = "LIGHT %d WENT OUT",
		StampReady = "LIGHT %d READY",
		StampPower = "THE EXIT DOOR HAS POWER",
		StampLive = "THE EXIT DOOR IS STARTING",
		StampChopper = "ONE MINUTE TO GO",
		PromptMast = "EXIT DOOR",
		ArrowMast = "EXIT DOOR",
		ArrowTower = "LIGHT %d",
		PadHeading = "LIGHT %d · PANEL",
		SwitchTitle = "LIGHT %d · SWITCHES",
		PanelTitle = "LIGHT %d · %s",
	}),
	Guide = table.freeze({
		Brief = table.freeze({
			Title = "TONIGHT'S JOB",
			Rows = table.freeze({
				table.freeze({
					picture = "LightTower",
					say = "TURN ON THE LIGHTS",
					why = "FOLLOW THE ORANGE CABLE",
				}),
				table.freeze({
					picture = "Door",
					say = "POWER THE EXIT DOOR",
					why = "WHEN EVERY LIGHT IS ON",
				}),
				table.freeze({
					picture = "Team",
					say = "HOLD OUT, THEN GET OUT",
					why = "STAY ALIVE. STAY TOGETHER.",
				}),
			}),
		}),
		TowerGo = "GO TO LIGHT %d",
		TowerLook = "FOLLOW THE ORANGE CABLE",
		TowerFirst = "LIGHT %d GETS POWER WITH WAVE 1",
		TowerSoon = "LIGHT %d GETS POWER IN A MOMENT",
		ByTower = "IT'S RIGHT BY THE LIGHT",
		FuseFit = "PUT THE FUSE IN THE LIGHT",
		FuseCover = "COVER %s TO THE LIGHT",
		FuseGuard = "COVER %s AT THE LIGHT",
		CodeType = "TYPE %s AT THE LIGHT",
		FuelPour = "POUR IT IN AT THE LIGHT",
		KeyUse = "UNLOCK THE BOX AT THE LIGHT",
		PanelFix = "FIX THE WIRES AT THE LIGHT",
		TowerFix = "FIX LIGHT %d",
		BoxAny = "THE BOX ON ITS STAND",
		RingHelp = "GO AND HELP AT THE LIGHT",
		RingAgain = "LIGHT %d WENT OUT. TURN IT ON AGAIN",
		MastGo = "GO TO THE EXIT DOOR",
		MastGoSub = "FOLLOW THE ORANGE CABLE",
		MastHold = "SWITCH ON THE EXIT DOOR",
		SignalGo = "GO BACK TO LIGHT %d",
		FinaleMast = "HOLD THE EXIT DOOR",
		FinaleTower = "HOLD LIGHT %d",
		WaveMast = "THEN THE EXIT DOOR GETS POWER",
		WaveSignal = "THEN THE WAY OUT GETS POWER", -- the card cannot know yet whether there is a door
		UnderAttack = "LIGHT %d IS UNDER ATTACK",
		WentOut = "LIGHT %d WENT OUT",
		MarkTower = "LIGHT %d",
		MarkMast = "EXIT DOOR",
	}),
	Nudge = table.freeze({
		Close = " It's right by the light.",
		Lines = table.freeze({
			["Fuse:Find"] = "Light %d won't start without its fuse.",
			["Fuse:Carry"] = "The fuse goes in light %d. Get it there.",
			["Fuse:Connect"] = "The fuse is in light %d. Turn the wires in the box to connect it.",
			["Fuel:Find"] = "Light %d's generator is dry. It needs fuel.",
			["Fuel:Carry"] = "You've got the fuel. Pour it in at light %d.",
			["Key:Hunt"] = "One of them has the key to light %d. It's over his head. Kill him.",
			["Key:Find"] = "The key to light %d is on the ground. Pick it up.",
			["Key:Carry"] = "You've got the key. Unlock the box at light %d.",
			["Code:Find"] = "The code for light %d is on a note.",
			["Code:Half"] = "You've got half the code for light %d. The other half is on another note.",
			["Code:Enter"] = "You've got the code. Type it in at light %d.",
			["Switches:Find"] = "The switch order for light %d is on a tag.",
			["Switches:Throw"] = "You know the order. Set the switches at light %d.",
			Panel = "Light %d needs fixing first. It's the box on its stand.",
			Echo = "Light %d has no signal. Do what the lights on its box do.",
			Dial = "Light %d is off the air. Turn the knob on its box to a clean wave.",
			Crank = "Light %d's engine is off. Pull the cord on its box.",
			Fix = "Light %d needs fixing first. It's the box on its stand.",
			Ring = "Light %d is ready. Stand in the white circle, all of you.",
			Back = "Light %d isn't on yet. Get back in the circle.",
			Blocked = "There are zombies in light %d's circle. Kill them, or it won't turn on.",
			Mast = "The exit door has power. Follow the cable and switch it on.",
			Signal = "Go back to light %d and switch on the signal.",
			SignalStart = "Go back to where you started and switch on the signal.",
		}),
	}),
})

-- Whether the live map's Campaign is FIND THE WAY OUT. By the attribute both sides have (MapService writes it as a map loads).
function CampaignConfig.wayOut(): boolean
	local id = game:GetService("Workspace"):GetAttribute("FL_CurrentMap")
	local map = if typeof(id) == "string" then MapConfig.get(id) else nil
	return map ~= nil and map.wayOut == true
end

-- A per-roster table's row for this headcount, clamped into the table.
function CampaignConfig.perRoster(row: { number }, roster: number?): number
	local count = math.clamp(math.floor(tonumber(roster) or 1), 1, #row)
	return row[count]
end

-- 1 + WorkerStep for every worker past the first, capped at MaxWorkers; 0 for none.
function CampaignConfig.crewRate(workers: number): number
	local towers = CampaignConfig.Towers
	local n = math.min(math.floor(tonumber(workers) or 0), towers.MaxWorkers)
	if n <= 0 then
		return 0
	end
	return 1 + towers.WorkerStep * (n - 1)
end

--[[ A light tower's note or tag (TowerPuzzles.Note, .Tag, .Lines) as the live map says it: in a maze there
     is a light, and no sky for a helicopter. The code, the order and the number are left as they were rolled. ]]
local PAPER = table.freeze({
	{ "LIGHT TOWER", "LIGHT" },
	{ "TOWER", "LIGHT" },
	{
		"RADIO SAYS A CHOPPER CAN SEE THESE FROM MILES OUT%.",
		"THE DOOR DOWN THE HALL IS ON THE SAME CIRCUIT.",
	},
})
function CampaignConfig.paper(text: string): string
	if CampaignConfig.wayOut() then
		for _, swap in PAPER do
			text = string.gsub(text, swap[1], swap[2])
		end
	end
	return text
end

-- TONIGHT'S JOB as every other map has it, for HOW TO PLAY outside a round, whatever map was played last.
CampaignConfig.TowersJob = CampaignConfig.Guide.Brief

--[[ On a FIND THE WAY OUT map a word in WayOutWords is said in place of the one above, at the moment it is
     asked for: this file is read once and the map changes under it. So nobody may copy a word out of these as
     their own file loads: what they get is whichever map was up that second. ]]
local function worded<T>(plain: T, there: { [string]: any }): T
	return (
		setmetatable({}, {
			__index = function(_, key)
				local other = there[key]
				return if other ~= nil and CampaignConfig.wayOut() then other else (plain :: any)[key]
			end,
			__newindex = function()
				error("CampaignConfig's words are read only", 2)
			end,
		}) :: any
	) :: T
end
CampaignConfig.Copy = worded(CampaignConfig.Copy, CampaignConfig.WayOutWords.Copy :: any)
CampaignConfig.Guide = worded(CampaignConfig.Guide, CampaignConfig.WayOutWords.Guide :: any)
CampaignConfig.Nudge = worded(CampaignConfig.Nudge, CampaignConfig.WayOutWords.Nudge :: any)

return table.freeze(CampaignConfig)
