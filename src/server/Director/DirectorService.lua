--!nonstrict
--[[
	DirectorService — the pacing brain.

	This is the system that separates Fading Light from a wave shooter. It does
	not spawn on a timer. It reads how hard the team is being pressed, and when
	that read gets high it DELIBERATELY BACKS OFF, so the next horde lands on a
	team that has had just enough time to relax, heal, spread out and start
	talking again. The rhythm is the product; the zombies are just how the rhythm
	is delivered.

	Three loops run on top of each other:

	  intensity   a 0-1 per-survivor read of the last few seconds. It rises from
	              damage, pins, incaps, crowding and low health, and falls on its
	              own. The Director reads the TEAM'S PEAK rather than the average
	              — pacing should follow whoever is having the worst time, not be
	              diluted by the three people who are fine.

	  pacing      Relax -> BuildUp -> SustainPeak -> PeakFade -> Relax, with a
	              minimum dwell so the state cannot flicker and a maximum so a
	              turtling team cannot stall the map out forever.

	  population  each state names a TARGET number of commons. The Director
	              trickles toward it in small batches. A target is never a dump:
	              spawning forty bodies in one frame is both a framerate cliff
	              and a worse experience than a stream that keeps arriving from
	              somewhere you have to keep watching.

	Everything expensive is bounded. One Heartbeat connection drives the whole
	system at TICK_RATE (this is a strategic system, not a physics one), spawn
	requests drain through a single queue at a fixed rate per tick, and the
	intensity pass allocates nothing per survivor.

	── WAVES ────────────────────────────────────────────────────────────────────

	Fading Light is not a campaign. A round is fifteen waves on a fixed schedule,
	and RoundService owns that schedule. So the Director no longer invents WHEN
	pressure happens — it is handed a budget on every phase change and decides
	WHAT and HOW MUCH inside it:

	    DirectorService:setWaveBudget(budget)   populationScale, spawnRateScale,
	                                            maxSpecialsAlive, specialInterval,
	                                            waveIndex, isBreather
	    DirectorService:releaseBoss(kind)       a Tank or a Witch, placed now
	    DirectorService:setActive(active)       prep, post-round, lobby

	The wave sets the CEILING. Everything above still runs underneath it: the
	intensity read is unchanged, the pacing machine still moves between Relax and
	SustainPeak inside a wave, and the spawn rules still refuse to put a body in
	somebody's field of view. What the budget changes is the size of the room the
	Director gets to move around in.

	── THE SHAPE OF A WAVE ──────────────────────────────────────────────────────

	In Classic and Campaign the pacing machine does not decide when a wave has its
	peak: Director/WaveShape does. Left to itself the machine only ever peaked
	because the team was already in trouble (112 of 127 times over whole rounds),
	which is the biggest horde for whoever is losing, and what this header promises
	is the opposite. So RoundService calls beginShape as a wave begins, and the wave
	is quiet, a warning, a wall from one side, clearing up and calm, through the same
	four states. High intensity can then only hold the next wall back.

	The machine below still runs everything else: Versus, EVERY MAN FOR THEMSELVES,
	and a place with no RoundService. A breather is Relax in every mode, whatever
	the team's intensity says, and nothing of the horde is sent in one.

	── THE BAND ─────────────────────────────────────────────────────────────────

	The Director's whole decision each tick is one scalar, `pressure`, and it is
	multiplied into BOTH the common-infected target and the spawn rate — so a
	single choice ("how hard am I leaning on these people") shows up as fewer
	bodies AND longer gaps between them, which together is what a player actually
	reads as the game easing off. One number, two effects, no way for them to
	disagree.

	    1.25   healthy team, quiet last few seconds   a quarter above the wave
	    1.00   the wave definition's own baseline
	    0.45   team at the hurt threshold, or intensity at PeakThreshold

	Why 0.45 at the bottom: roughly halving the horde is the smallest change that
	reads as relief from inside a fight. A gentler floor (0.7, 0.8) is invisible
	while you are shooting, which makes the entire mechanism pointless. Wave 6's
	SustainPeak ask of 46 x 1.35 — already past the roster's ceiling of 60 — falls
	to 28. The room visibly empties, the team gets to move, and it is still a wave.

	Why only 1.25 at the top: the wave schedule IS the difficulty curve. A
	Director that rewards a coasting team with 60% more bodies turns wave 3 into
	wave 5 and flattens the shape the whole round is built around. A quarter more
	is pressure a good team feels without the round losing its identity.

	Between those ends it is linear in `stress`, which is the WORSE of two reads,
	each normalised at the config's own line for it — the same reasoning that
	makes team intensity a peak rather than an average:

	    intensity   0 at rest, 1 at DirectorConfig PeakThreshold (0.80)
	    health      0 at full team health, 1 once SurvivorService's team fraction
	                has fallen to GameConfig HurtThreshold / MaxHealth (0.40)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local EveryManConfig = require(Shared.Config.EveryManConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local ModifierConfig = require(Shared.Config.ModifierConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local SpawnPlacement = require(script.Parent.SpawnPlacement)
local TeamForm = require(script.Parent.Parent.Round.TeamForm)
local WaveShape = require(script.Parent.WaveShape)

local INTENSITY = DirectorConfig.Intensity
local PACING = DirectorConfig.Pacing
local POPULATION = DirectorConfig.Population
local SPAWNING = DirectorConfig.Spawning
local SPECIALS = DirectorConfig.Specials
local BOSSES = DirectorConfig.Bosses
local PANIC = DirectorConfig.PanicEvent

local STATE = Enums.PacingState

--[[ Bosses excluded — they are released by RoundService at wave start, never by
     the special budget. The config is frozen, so this list never changes and is
     built once rather than rebuilt (and re-sorted) on every Director tick. ]]
local SPECIAL_IDS = InfectedConfig.getSpecialIds()

--[[ The most specials that can physically be alive, summed from each kind's own
     maxAlive. A wave asking for more than the roster allows is asking for a
     number the game cannot produce, so the budget is clamped to it on the way in
     rather than silently starving the special timer every tick. ]]
local SPECIAL_ALIVE_CEILING = 0
for _, id in SPECIAL_IDS do
	local definition = InfectedConfig.get(id)
	if definition then
		SPECIAL_ALIVE_CEILING += definition.maxAlive
	end
end

-- The specials whose hold only a teammate can break. See GameModeConfig.Headcount's holdersFrom.
local HOLDS = table.freeze({
	[Enums.Infected.Hunter] = true,
	[Enums.Infected.Jockey] = true,
	[Enums.Infected.Charger] = true,
	[Enums.Infected.Tongue] = true,
})

--[[ The Director may never ask for more Commons than the roster allows alive.
     Wave 15's 1.7x on SustainPeak's 46 asks for 78 against InfectedConfig's
     ceiling of 60, and the difference is pure waste: the queue keeps running
     full placement searches for rigs InfectedService then refuses to build. ]]
local COMMON_CEILING = InfectedConfig.get(Enums.Infected.Common).maxAlive

--[[ The config's special jitter expressed as a FRACTION of its own base
     interval, so a wave that asks for one special every 18s gets the same ±38%
     variation the 26s baseline was tuned with, rather than a flat ±10s that
     would swamp a short interval and barely register on a long one. ]]
local SPECIAL_JITTER_FRACTION = SPECIALS.IntervalJitter / math.max(SPECIALS.BaseInterval, 1e-3)

-- The pressure band. See THE BAND in the header for why these two numbers.
local BAND_PUSH = 1.25
local BAND_BACKOFF = 0.45

--[[ What the band is pinned to while a teammate is down and gettable: exactly
     the wave definition's own baseline. Not a floor — a pin. See THE RESCUE in
     _updatePressure for why neither easing nor pushing is right there. ]]
local RESCUE_BASELINE = 1.0

--[[ Team health, normalised so that 1 is "the average survivor is as hurt as the
     game's own definition of hurt". Derived rather than invented: below
     HurtThreshold a survivor limps and every infected in the map can hear them. ]]
local HURT_FRACTION = GameConfig.Survivor.HurtThreshold / GameConfig.Survivor.MaxHealth
local HEALTH_STRESS_SPAN = math.max(1 - HURT_FRACTION, 1e-3)

--[[ 8Hz. Pacing decisions happen on the scale of seconds, so anything faster is
     spent CPU with no visible product; anything slower and a batch of seven at
     SustainPeak cannot be spread thinly enough to hide the cost. ]]
local TICK_RATE = 8
local TICK_INTERVAL = 1 / TICK_RATE

--[[ A server hitch must not hand every survivor a second of accumulated
     proximity intensity in one step. ]]
local MAX_TICK_DELTA = 0.5

--[[
	Rigs actually built per tick. At 8Hz this is 16 spawns a second, comfortably
	above the 12.7/s that SustainPeak's batch of 7 every 0.55s asks for, while
	still guaranteeing that no single frame ever pays for more than two rigs.
	This is the whole reason the spawn queue exists.
]]
local MAX_SPAWNS_PER_TICK = 2

--[[ A backlog larger than this means placement is starving, not that the
     Director is behind. Dropping requests is correct: the population deficit is
     recomputed every interval and will simply ask again. ]]
local MAX_QUEUED_SPAWNS = 64

--[[
	How far a reused placement point is scattered, so a batch does not stack into
	one silhouette for the second before their brains pick different paths.

	It is NOT free, which is what the comment here used to say. Two and a half
	studs is most of a body: scattered off a point cleared next to a wall, a car,
	a railing or a stair riser — which is most of a street — the rig appears with
	its torso in the geometry, invisible to every client, and its brain walks it
	at the team from inside. "Some zombies do not spawn and you take damage
	anyway" is that bug, reported from the only seat it can be seen from.

	So the scattered point is re-settled through SpawnPlacement.settle, and a
	scatter that lands somewhere a body does not fit falls back to the centre.
	One raycast and one box test per spawn, on the cached path only.
]]
local SPAWN_SPREAD = 2.5

--[[ Placement failures are reported at most this often. A Director that cannot
     find room says so once every few seconds with a count, rather than turning
     the output window into a wall of identical warnings. ]]
local STARVATION_WARN_INTERVAL = 8

--[[ Much rarer than the starvation report: crowding is information rather than a
     fault, and a line about it every eight seconds would bury the ones that
     matter. ]]
local CROWDING_WARN_INTERVAL = 45

--[[
	Backoff after a failed placement search.

	A team standing in the open with clear sight lines in every direction can
	legitimately have nowhere legal to spawn, and without this the Director would
	re-run a 24-attempt search — up to a hundred raycasts — sixteen times a
	second for as long as they stand there. Nothing is lost by waiting: the
	population deficit is recomputed every interval and asks again.
]]
local PLACEMENT_BACKOFF = 0.35
--[[ For how long after its first search a special, or one of a panic or an event, is still tried for. They are asked
     for once, and were gone when eight people happened to look everywhere at that moment. ]]
local TRY_FOR = 6

--[[ How long a boss waits before trying again after a failed placement. A boss
     keeps its flow slot until it is actually standing in the level, so this is
     the difference between "the Tank arrives a second late" and "the Tank runs
     a full placement search eight times a second until the sight lines move". ]]
local BOSS_RETRY_INTERVAL = 1.5

--[[
	The DirectorEvent vocabulary. MusicController and any other presentation
	system must match these strings exactly; nothing else in the game decides
	what music plays.

	  Pacing        every state change, with the new state and the intensity
	  HordeIncoming entering SustainPeak — the horde cue
	  Calm          entering Relax — drop back to ambient
	  Boss          a Tank or a Witch was just placed
	  Special       a special was just placed (a sting, not a track)
	  Panic         a panic event sets out from a position
	  SurgeWarning  a wall of the wave's is coming: { wave, position, side, seconds },
	                `side` the way to it from the middle of the team, flat, a unit
	                long, or nil. Once in a while nothing follows (WaveShape)
]]
local EVENT = table.freeze({
	Pacing = "Pacing",
	HordeIncoming = "HordeIncoming",
	Calm = "Calm",
	Boss = "Boss",
	Special = "Special",
	Panic = "Panic",
	SurgeWarning = "SurgeWarning",
})

local SOURCE_POPULATION = "population" -- WaveShape asks by this name too
local SOURCE_PANIC = "panic"
local SOURCE_SPECIAL = "special"
local SOURCE_BOSS = "boss"
local SOURCE_EVENT = "event" -- a few bodies for one moment, out of one place: see sendFrom

--[[
	What RoundService hands over on every phase change. Every field is a CEILING
	or a BASELINE the Director works inside, never an order to spawn something.
]]
export type WaveBudget = {
	populationScale: number, -- multiplier on the pacing state's common target
	spawnRateScale: number, -- multiplier on how fast they arrive
	maxSpecialsAlive: number, -- hard cap on live specials, 0 for none
	specialInterval: number, -- seconds between specials during this wave
	headcount: number?, -- players the round is for, GameModeConfig.Headcount's row
	waveIndex: number, -- 1-7, or 0 during prep
	isBreather: boolean, -- the calm between two waves
}

--[[ What the Director uses before RoundService says otherwise, and what it falls
     back to field by field when a budget arrives incomplete. These reproduce the
     pre-wave behaviour exactly, so a test place with no RoundService — pressing
     Play on the placeholder map — still gets a working Director. ]]
local DEFAULT_BUDGET: WaveBudget = table.freeze({
	populationScale = 1,
	spawnRateScale = 1,
	maxSpecialsAlive = SPECIALS.MaxAliveTotal,
	specialInterval = SPECIALS.BaseInterval,
	waveIndex = 0,
	isBreather = false,
})

local DirectorService = {}

--[[ (position: Vector3, side: Vector3?, seconds: number, fake: boolean): the howl went up, and a wall is that many
     seconds away. What SurgeWarning tells the screens, for whoever is on the server, with whether anything follows. ]]
DirectorService.surgeWarned = Signal.new()

--[[ The spawn queue's cap, MAX_QUEUED_SPAWNS, readable from outside, so a
     line that quotes it (TestSwitches' refusal when a Tank meets a full
     queue) never goes on quoting an old number. A copy for reading only:
     _enqueue reads the local, so writing this changes nothing. ]]
DirectorService.MaxQueuedSpawns = MAX_QUEUED_SPAWNS

--[[ (newState: string, oldState: string) ]]

local random = Random.new()

--[[
	Spawn option tables, reused. SpawnPlacement.find never retains the table it
	is handed, so mutating these in place is safe and keeps the busiest path in
	the Director allocation-free.
]]
local POPULATION_OPTIONS = {
	minDistance = SPAWNING.MinDistanceFromSurvivor,
	maxDistance = SPAWNING.MaxDistanceFromSurvivor,
	requireOutOfSight = SPAWNING.RequireOutOfSight,
	minFlowAhead = SPAWNING.MinFlowAhead,
	maxFlowAhead = SPAWNING.MaxFlowAhead,
	attempts = SPAWNING.MaxSpawnAttempts,
}

--[[
	The flank window: the same search, inverted, so the group forms BEHIND the
	team instead of ahead of it.

	Being cut off from the way you came is a genuinely different kind of pressure
	from being blocked, and a Director that only ever arrives from in front
	teaches a team to face one way and stop checking. Alternating between the two
	is most of what stops that.
]]
local FLANK_OPTIONS = {
	minDistance = SPAWNING.MinDistanceFromSurvivor,
	maxDistance = SPAWNING.MaxDistanceFromSurvivor,
	requireOutOfSight = SPAWNING.RequireOutOfSight,
	minFlowAhead = -SPAWNING.MaxFlowAhead,
	maxFlowAhead = -SPAWNING.MinDistanceFromSurvivor * 0.5,
	attempts = SPAWNING.MaxSpawnAttempts,
}

--[[ The Witch's. She sits and cries, and it is for the team to find out where: never in a boss arena, further
     off than anything else, and out of everybody's line and not only out of their view, or she would be put down in
     the open behind their backs. See WITCH_HIDES for how long that is insisted on. ]]
local WITCH_OPTIONS = {
	minDistance = 90,
	maxDistance = SPAWNING.MaxDistanceFromSurvivor,
	requireOutOfSight = true,
	unseen = true,
	minFlowAhead = -math.huge, -- on any side of them, not only the way they are going
	maxFlowAhead = math.huge,
	attempts = SPAWNING.MaxSpawnAttempts * 2,
}

--[[ Seconds after she was asked for in which only such a place will do. A street with no corner in it has none, and a
     round that promised her should not go without: then it is any place as far off that nobody is looking at. ]]
local WITCH_HIDES = 25

-- A few bodies sent from this near a place come out of the place itself, and not from a ring round it (sendFrom).
local FROM_THERE = 30

local ANCHORED_OPTIONS = {
	minDistance = SPAWNING.MinDistanceFromSurvivor,
	maxDistance = PANIC.SpawnRadius,
	requireOutOfSight = SPAWNING.RequireOutOfSight,
	attempts = SPAWNING.MaxSpawnAttempts,
	anchor = Vector3.zero,
}

--[[
	The round temperament's multiplier for one dimension, or 1 when the layer is
	not up. Looked up per call rather than cached: DirectorTemperament rerolls
	its mood between waves — and mid-wave when the round is Erratic — so a cached
	scalar would quietly freeze the personality in place.
]]
local function temperamentScale(dimension: string): number
	local temperament = Registry.find("DirectorTemperament")
	if not temperament then
		return 1
	end
	if dimension == "population" then
		return temperament:getPopulationScale()
	elseif dimension == "spawnRate" then
		return temperament:getSpawnRateScale()
	elseif dimension == "specialInterval" then
		return temperament:getSpecialIntervalScale()
	end
	return 1
end

local function broadcast(kind: string, payload: any?)
	Remotes.Event.DirectorEvent:FireAllClients({ kind = kind, payload = payload })
end

--[[ Attributes replicate on write, so a value that has not changed is pure
     network cost. Every global the Director owns goes through here. ]]
local function setGameAttribute(name: string, value: any)
	if Workspace:GetAttribute(name) ~= value then
		Workspace:SetAttribute(name, value)
	end
end

local function rollFlowInterval(interval: number, jitter: number): number
	return math.max(1, interval + random:NextNumber(-jitter, jitter))
end

--[[ Studio's Calm switch (TestSwitches, FL_DebugTest "Calm"): while it is on,
     nothing but a boss leaves the spawn queue. Looked up by name when asked,
     the switch read first, then RunService:IsStudio() only while it is on, so
     a live server can never be made calm by anything left in memory. ]]
local function calmMode(): boolean
	local switches = Registry.find("TestSwitches")
	return switches ~= nil
		and typeof(switches.isCalm) == "function"
		and switches.isCalm() == true
		and RunService:IsStudio()
end

-- ════════════════════════════════════════════════════════════════════════════
--  Lifecycle
-- ════════════════════════════════════════════════════════════════════════════

--[[
	The Director's own clock, which stops while the game is paused.

	Every deadline this service holds — the next spawn, the next special, the
	panic event's waves, the pacing state's dwell time — is an absolute stamp in
	this clock's space. Freezing the clock therefore freezes all of them at once,
	with no list of fields to remember to shift and no chance of forgetting the
	one that was added last week. That is the whole reason it exists rather than
	a resume() that walks a dozen numbers forward.

	os.clock rather than server time, unchanged: none of these stamps leaves the
	server, so none of them has to agree with a client about anything.
]]
function DirectorService:_now(): number
	if self._pausedAt > 0 then
		return self._pausedAt - self._pauseOffset
	end
	return os.clock() - self._pauseOffset
end

--[[ Stops the Director dead. Nothing spawns, nothing escalates, and the clock
     above stops moving so the round resumes into the same decision it was about
     to make rather than into a backlog of them. ]]
function DirectorService:setPaused(on: boolean)
	local wanted = on == true
	if wanted == (self._pausedAt > 0) then
		return
	end
	if wanted then
		self._pausedAt = os.clock()
	else
		local away = os.clock() - self._pausedAt
		self._pauseOffset += away
		self._pausedAt = 0
		-- A silence ends at a time of the server's, for the screens (see hush): it waits with the rest.
		local quiet = Attributes.get(Workspace, Attributes.Game.HushUntil, 0) or 0
		if quiet > Workspace:GetServerTimeNow() - away then
			Attributes.set(Workspace, Attributes.Game.HushUntil, quiet + away)
		end
	end
end

function DirectorService:init()
	self._trove = Trove.new()

	--[[ Declared before anything reads the clock, because _now subtracts them and
	     the very next line is the first read. ]]
	self._pausedAt = 0
	self._pauseOffset = 0

	self._state = STATE.Relax
	self._stateEnteredAt = self:_now()
	self._stateIntensity = 0
	self._teamIntensity = 0

	-- Wave state. `_waveMode` latches on the first setWaveBudget and never
	-- clears: it is how the Director knows a RoundService exists at all, and
	-- several campaign-era rules below are wrong the moment one does.
	self._budget = DEFAULT_BUDGET
	self._waveMode = false
	self._active = true

	-- The wave under way, in Classic and Campaign: WaveShape's, or nil for the machine's own pacing.
	self._shape = nil
	self._wallCalledAt = -math.huge
	self._witchHidesUntil = -math.huge

	self._pressure = 1
	self._healthStress = 0
	self._intensityStress = 0

	self._intensity = {} :: { [Player]: number }
	self._survivors = {} :: { Player }
	self._characters = {} :: { Model }
	self._positions = {} :: { Vector3 }
	self._nearby = {} :: { number }

	self._queue = {}
	self._queueHead = 1
	self._queueTail = 0
	self._dropped = 0

	-- A placement is expensive and a batch arriving from one doorway reads far
	-- better than a batch scattered around the room, so the last good point is
	-- reused for VisibilityGracePeriod seconds — which is precisely what that
	-- config field describes: newly spawned infected ignore the sight rule for a
	-- moment after a point has been cleared.
	self._placement = nil

	self._nextPopulationAt = 0
	self._lastSpecialAt = 0
	self._specialRoll = SPECIALS.BaseInterval
	self._specialsSpawned = 0
	-- When a special who holds people was last there or on his way, for somebody alone (_mayHold).
	self._holderAt = -math.huge

	self._nextTankFlow = rollFlowInterval(BOSSES.TankFlowInterval, BOSSES.TankFlowJitter)
	self._nextWitchFlow = rollFlowInterval(BOSSES.WitchFlowInterval, BOSSES.WitchFlowJitter)
	self._bossRetryAt = 0
	self._placementBackoffUntil = 0

	self._panic = {
		active = false,
		position = Vector3.zero,
		wavesLeft = 0,
		nextWaveAt = 0,
		endsAt = 0,
	}

	self._starved = 0
	self._starvedReason = ""
	--[[ The wave ledger. Counted separately from the warning tallies above,
	     which reset on their own interval and would otherwise straddle two
	     waves — the whole point of these is that they line up with one. ]]
	self._waveSpawned = 0
	self._waveStarved = 0
	self._waveCrowded = 0
	self._waveReasons = {} :: { [string]: number }
	--[[ Scatter offsets that landed somewhere a body does not fit. Not a failure
	     — the spawn still happens, at the centre — but a MAP reading: a level
	     whose only clear placements are single body-widths is one where the
	     horde arrives in a stack, and the number says so without anybody having
	     to stand there and count. ]]
	self._crowded = 0
	self._starvedWarnedAt = -math.huge
	self._crowdedWarnedAt = -math.huge
	--[[ Somebody is down and the team can still reach them. Set by _updatePressure
	     once a tick; read by the pacing state machine, which must not announce a
	     lull over a survivor bleeding out. ]]
	self._rescuing = false
	self._shortStress = 0

	self._accumulator = 0
end

--[[ One line per stuck spot per round, keyed to a coarse grid cell. A node a
     body cannot leave produces a report every time the Director uses it, and a
     warning that repeats every half-minute is a warning nobody reads. ]]
--[[ How close a reaped body has to be to a spawn node before that node is what
     gets blamed. Wider than a body and narrower than a room: a body reaped well
     away from every node walked there under its own power. ]]
local NODE_BLAME_RADIUS = 40

--[[
	The two ends of "how far did it get", in studs of displacement.

	A Common walks nine studs a second and the maroon window is twenty-five, so a
	body free to move covers well over two hundred. Below CONFINED it never left
	the space it appeared in; above TRAVELLED it plainly went somewhere and then
	stopped. The gap between them is where the answer is genuinely ambiguous, and
	the report says so rather than picking one.
]]
local DRIFT_CONFINED = 24
local DRIFT_TRAVELLED = 90

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[DirectorService] " .. message)
end

--[[
	The spawn node nearest a point, by NAME, or nil.

	Coordinates are true and nearly useless: finding "(-132, 52, 259)" in Studio
	means eyeballing the 3D view, while a name is something you can type into the
	Explorer's search box and be looking at in a second. The Director already
	knows every node — it spawns at them — so the report may as well say which
	one rather than making a person work it out.
]]
local function nearestNodeName(position: Vector3): string?
	local level = Registry.find("LevelService")
	if not level or typeof(level.getSpawnNodes) ~= "function" then
		return nil
	end
	local ok, nodes = pcall(level.getSpawnNodes, level)
	if not ok or typeof(nodes) ~= "table" then
		return nil
	end

	local best, bestSquared = nil, math.huge
	for _, node in nodes :: { BasePart } do
		if node and node.Parent then
			local squared = (node.Position - position).Magnitude ^ 2
			if squared < bestSquared then
				best, bestSquared = node, squared
			end
		end
	end
	--[[ Only when it is actually near. A body reaped a hundred studs from every
	     node walked there and got stuck on scenery, and naming the closest node
	     would send somebody to inspect a node that is fine. ]]
	if best and bestSquared <= NODE_BLAME_RADIUS * NODE_BLAME_RADIUS then
		return best.Name
	end
	return nil
end

function DirectorService:start()
	--[[
		A body that gets stuck is still worth hearing about.

		InfectedService says so when a common it placed has spent half a minute
		unable to close a single stud on anybody, and `fromSpawn` distinguishes
		"never went anywhere at all" from "chased, fell behind, gave up". The
		first one means a spawn node is somewhere a body cannot leave, and the
		only thing that can fix that is a person moving the node — so it is
		reported rather than worked around.

		The Director spawns at the level's tagged nodes, and one that has lost two
		bodies is left out for the rest of the round (SpawnPlacement.lostFrom): the
		horde is thinner for every body that never comes. Never in silence. The line
		below names the node, because moving it is still what mends it.
	]]
	local infected = Registry.find("InfectedService")
	if infected and infected.marooned then
		self._trove:add(
			infected.marooned:connect(
				function(position: Vector3, fromSpawn: boolean, spawnedAt: Vector3?, window: number?)
					if not fromSpawn then
						return
					end

					--[[
					Blamed at the SPAWN point, reported from both, and honest about
					the middle.

					This looks for a node near where the body was PUT rather than
					where it was reaped: a body that never closed ground on the team
					can still have wandered sideways, and searching near the reaped
					position finds nothing and concludes, wrongly, that the body
					walked there on its own.

					How far it got is the diagnosis, but only at the ends of the
					range. A Common walks nine studs a second and the window is
					twenty-five, so a body free to move covers well over two
					hundred: barely moving means an enclosure, and going a long way
					means the node was fine and the route was not.

					In between it genuinely could be either a small courtyard or an
					early wedge just outside one. The first version of this said
					"the node is probably fine" about a body that managed
					twenty-six studs in twenty-five seconds, which is a coin flip
					dressed as a conclusion — "go and look" is worth more.
				]]
					local origin = spawnedAt or position
					SpawnPlacement.lostFrom(origin)
					local node = nearestNodeName(origin)
					local drifted = math.floor((position - origin).Magnitude)
					local seconds = math.floor(window or 0)

					local verdict
					if drifted < DRIFT_CONFINED then
						verdict = "It barely moved, so it is walled in where it appeared — check the "
							.. "node for a roof, a fence, or a sealed courtyard."
					elseif drifted < DRIFT_TRAVELLED then
						verdict = "That is not far enough to have gone anywhere and not near enough to "
							.. "be obviously walled in — either a small enclosure, or a wedge just "
							.. "outside one. Stand at the node in Studio and look for the way out."
					else
						verdict = "It travelled, so the node is probably fine and something on the "
							.. "route between there and the team is not."
					end

					warnOnce(
						string.format(
							"stuck:%s",
							node or string.format("%d:%d", origin.X // 16, origin.Z // 16)
						),
						if node
							then string.format(
								"bodies from the FL_SpawnNode named %q are not reaching the team. "
									.. "Spawned at (%d, %d, %d) and reaped %d stud(s) away after %ds "
									.. "without closing any ground on anybody. %s",
								node,
								origin.X,
								origin.Y,
								origin.Z,
								drifted,
								seconds,
								verdict
							)
							else string.format(
								"a body spawned near (%d, %d, %d) never closed any ground on the team "
									.. "in %ds, and no spawn node is within %d studs of where it "
									.. "started — so it was placed by the ring fallback rather than at "
									.. "a node, which means the map wants more FL_SpawnNode parts near "
									.. "the route.",
								origin.X,
								origin.Y,
								origin.Z,
								seconds,
								NODE_BLAME_RADIUS
							)
					)
				end
			)
		)
	end

	local now = self:_now()
	self._stateEnteredAt = now
	self._lastSpecialAt = now
	self._specialRoll = self:_rollSpecialInterval()
	self._nextPopulationAt = now

	local survivors = Registry.find("SurvivorService")
	if survivors then
		-- Incaps and pins are one-shot spikes rather than per-second pressure:
		-- the sustained part of being held is already paid for by the damage the
		-- attacker deals and by the crowd it draws, and stacking a per-second
		-- weight on top would pin the Director at peak for the whole rescue —
		-- exactly when it should be backing off so the rescue can happen.
		if survivors.stateChanged then
			self._trove:add(survivors.stateChanged:connect(function(player, newState)
				if newState == Enums.SurvivorState.Incapacitated then
					self:addIntensity(player, INTENSITY.IncapWeight)
				elseif newState == Enums.SurvivorState.Pinned then
					self:addIntensity(player, INTENSITY.PinnedWeight)
				elseif newState == Enums.SurvivorState.Dead or newState == Enums.SurvivorState.Spectating then
					self._intensity[player] = nil
				end
			end))
		end
	else
		warn("[DirectorService] SurvivorService is not registered; intensity will only read proximity")
	end

	self._trove:connect(Players.PlayerRemoving, function(player)
		self._intensity[player] = nil
	end)

	self:_publish()

	-- THE loop. One connection for the entire Director.
	self._trove:connect(RunService.Heartbeat, function(delta)
		--[[ The accumulator is thrown away rather than kept, and that is the point:
		     a frozen clock alone would stop every DEADLINE firing but would still
		     hand _tick a dt of however long the pause lasted, and the intensity
		     decay reads dt directly. Sixty seconds of decay in one step is a team
		     that comes back from a pause looking calm to a Director that was
		     about to send a horde. ]]
		if self._pausedAt > 0 then
			self._accumulator = 0
			return
		end
		self._accumulator += delta
		if self._accumulator < TICK_INTERVAL then
			return
		end
		local step = math.min(self._accumulator, MAX_TICK_DELTA)
		self._accumulator = 0
		self:_tick(step, self:_now())
	end)
end

function DirectorService:destroy()
	self._trove:destroy()
end

-- ════════════════════════════════════════════════════════════════════════════
--  Tick
-- ════════════════════════════════════════════════════════════════════════════

function DirectorService:_tick(dt: number, now: number)
	self:_refreshSurvivors()
	self:_updateIntensity(dt)
	self:_updatePressure()
	self:_updatePacing(now)

	--[[ The personality layer ticks first so every decision below this line sees
	     the same mood. Erratic rerolls itself here; everything else is a no-op. ]]
	local temperament = Registry.find("DirectorTemperament")
	if temperament then
		temperament:update()
		temperament:updateSkill(#self._characters)
	end

	if self:_isPlaying() then
		self:_updatePopulation(now)
		self:_updateSpecials(now)
		self:_updateBosses(now)
		self:_updatePanic(now)
		self:_drainQueue(now)
	end

	self:_publish()
	self:_reportStarvation(now)
	self:_reportCrowding(now)
end

--[[ The Director runs whenever there is somebody left to press and RoundService
     has not switched it off for prep or a scoreboard. The RoundState check stays
     as a backstop: a wipe must silence the horde even if nothing calls
     setActive, because a Director spawning over a dead team is unwatchable. ]]
function DirectorService:_isPlaying(): boolean
	if not self._active or #self._survivors == 0 then
		return false
	end
	local round = Attributes.get(Workspace, Attributes.Game.RoundState, Enums.RoundState.InProgress)
	return round ~= Enums.RoundState.TeamWipe and round ~= Enums.RoundState.Victory
end

function DirectorService:_refreshSurvivors()
	local service = Registry.find("SurvivorService")
	if not service then
		table.clear(self._survivors)
		table.clear(self._characters)
		return
	end
	self._survivors = service:getAliveSurvivors()
	self._characters = service:getSurvivorCharacters()
end

-- ════════════════════════════════════════════════════════════════════════════
--  Wave budget
--
--  RoundService owns the schedule; this is where it hands over. Everything
--  arriving here is treated as untrusted input even though it comes from
--  another server module: the two systems are built in parallel, and a Director
--  that throws on a missing field takes the whole round down with it.
-- ════════════════════════════════════════════════════════════════════════════

--[[ A finite number at or above `floor`, or the fallback. NaN is checked
     explicitly: it is the one value that survives every comparison below and
     would then poison every multiplication for the rest of the round. ]]
local function positive(value: any, fallback: number, floor: number): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge then
		return fallback
	end
	return math.max(value, floor)
end

--[[
	Installs the budget for the phase RoundService just entered.

	Called on EVERY phase change — prep, each wave start, each breather. The
	Director keeps whatever it already had for any field that arrives malformed,
	so a partially-built RoundService degrades to the previous phase's pacing
	rather than to no pacing at all.

	Neither scale needs an upper clamp: the common target is clamped to the
	roster's own ceiling and the spawn interval is floored at the tick rate, so
	an absurd number produces a saturated Director rather than a broken one.
]]
--[[ RoundService calls this on every phase change, which makes it the natural
     place to reroll the per-wave mood: a new wave gets a new lean, and the
     breather that precedes it does not. ]]
function DirectorService:setWaveBudget(budget: WaveBudget?)
	-- The Director inits late in the boot order. A neighbour that announces a
	-- phase from its own init() must not take that init down with a nil index.
	if not self._budget then
		warn("[DirectorService] setWaveBudget before init(); call it from start() or later")
		return
	end
	if typeof(budget) ~= "table" then
		warn("[DirectorService] setWaveBudget expects a table; keeping the current budget")
		return
	end

	local previous = self._budget
	local isBreather = budget.isBreather == true
	local waveIndex = math.floor(positive(budget.waveIndex, previous.waveIndex, 0))

	--[[ The wave that just ended, before the budget that ended it is applied —
	     so the line reports the target the finished wave was working to rather
	     than the one the next wave is about to get. RoundService calls this on
	     every phase change, which makes it the only place that knows a wave
	     boundary has happened. See _reportWave. ]]
	if waveIndex < previous.waveIndex then
		SpawnPlacement.forgetLost()
	end
	if waveIndex ~= previous.waveIndex or isBreather ~= previous.isBreather then
		self:_reportWave(previous.waveIndex, previous.isBreather == true)
	end

	self._budget = {
		populationScale = positive(budget.populationScale, previous.populationScale, 0),
		spawnRateScale = positive(budget.spawnRateScale, previous.spawnRateScale, 1e-3),
		maxSpecialsAlive = math.min(
			math.floor(positive(budget.maxSpecialsAlive, previous.maxSpecialsAlive, 0)),
			SPECIAL_ALIVE_CEILING
		),
		specialInterval = positive(budget.specialInterval, previous.specialInterval, 0),
		waveIndex = waveIndex,
		isBreather = isBreather,
		headcount = math.floor(positive(budget.headcount, previous.headcount or 4, 1)),
	}
	self._waveMode = true
	if isBreather or waveIndex == 0 then
		self._shape = nil
	end
	if waveIndex == 0 then
		WaveShape.forget()
	end

	--[[
		The phase boundary owns the pacing state; the intensity machine owns
		everything between two boundaries.

		Entering a breather drops straight to Relax so the horde and the music go
		quiet on the same frame — the calm is the entire reason the next wave
		lands, and a Relax state announced thirty seconds into it is a calm
		nobody got. Entering a wave starts at BuildUp so a wave never opens
		against Relax's 22-second minimum dwell, which on wave 1 would be a
		quarter of the wave spent at a target of four bodies.
	]]
	if isBreather then
		self:_setState(STATE.Relax)
		-- A special enqueued a moment before the horn is still a special landing
		-- during the calm. Population is dropped by _setState; this is the rest.
		self:_dropQueued(SOURCE_SPECIAL)
	elseif self._active and (previous.isBreather or waveIndex ~= previous.waveIndex) then
		-- Only for a Director that is playing: endRound parks it and then zeroes
		-- the budget, and this used to start the scoreboard at BuildUp.
		self:_setState(STATE.BuildUp)
	end

	-- _setState only does this when the state actually moved, and a budget change
	-- inside the same state still invalidates every request sized for the old one.
	self:_dropQueued(SOURCE_POPULATION)
	self._nextPopulationAt = self:_now()
end

--[[ A copy, never the live table: a caller that mutated this would be changing
     the Director's ceiling from outside with nothing to say it had happened. ]]
function DirectorService:getWaveBudget(): WaveBudget
	return table.clone(self._budget)
end

--[[
	Switches spawning on and off wholesale. Prep, the post-round scoreboard and
	the lobby are all "the Director is not playing"; a breather is NOT — that is
	a budget, in which nobody is sent and the team is still read.

	Intensity and the published attributes keep running while inactive: the HUD
	is still on screen during a scoreboard, and a frozen TeamIntensity is worse
	than a decaying one. Pacing is held at Relax, because nothing is being paced
	and the lobby's music follows it (see _updatePacing).
]]
function DirectorService:setActive(active: boolean)
	if self._panic == nil then
		warn("[DirectorService] setActive before init(); call it from start() or later")
		return
	end
	local wanted = active == true
	if self._active == wanted then
		return
	end
	self._active = wanted

	if not wanted then
		--[[ The ledger for the phase that just ended, while its budget is still
		     the live one. endRound parks the Director before it zeroes the
		     budget, and that zeroing does not move the wave index, so the
		     finale's line used to wait for the next round's prep and print
		     "target was 0", or never print at all. Empty ledgers print nothing. ]]
		self:_reportWave(self._budget.waveIndex, self._budget.isBreather == true)
		-- Everything queued belongs to a phase that no longer exists.
		self:_clearQueue()
		self._shape = nil
		self._panic.active = false
		self:_setState(STATE.Relax)
	elseif self._state == STATE.Relax then
		-- Coming back live out of a Relax the machine cannot leave for another 22
		-- seconds would spend the top of a wave at a target of four.
		self:_setState(STATE.BuildUp)
	end
end

function DirectorService:isActive(): boolean
	return self._active
end

-- ════════════════════════════════════════════════════════════════════════════
--  Intensity
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Adds to (or removes from) one survivor's intensity.

	Callers pass an ALREADY WEIGHTED amount — DamageService multiplies damage by
	DamageTakenWeight itself, and passes -KillRelief on a kill — so this stays a
	single, honest accumulator with one clamp and no opinions of its own.
]]
--[[ The slow skill read is fed from the same events that drive intensity, so it
     costs no new listeners. Damage and kills arrive here already. ]]
function DirectorService:_feedSkill(amount: number)
	local temperament = Registry.find("DirectorTemperament")
	if not temperament then
		return
	end
	if amount > 0 then
		temperament:recordDamage(amount / math.max(INTENSITY.DamageTakenWeight, 1e-6))
	else
		temperament:recordKill()
	end
end

function DirectorService:addIntensity(player: Player, amount: number)
	self:_feedSkill(amount)
	-- The Director inits last in the boot order; a neighbour that reports damage
	-- from its own init() must not take that init down with a nil index.
	if not self._intensity then
		return
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	if typeof(amount) ~= "number" or amount ~= amount then
		return
	end
	self._intensity[player] = math.clamp((self._intensity[player] or 0) + amount, 0, 1)
end

function DirectorService:getIntensity(player: Player): number
	return self._intensity[player] or 0
end

function DirectorService:getTeamIntensity(): number
	return self._teamIntensity
end

function DirectorService:_updateIntensity(dt: number)
	local survivors = self._survivors
	local count = #survivors
	local positions = self._positions
	local nearby = self._nearby

	table.clear(positions)
	table.clear(nearby)
	for index = 1, count do
		local character = survivors[index].Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			positions[index] = root.Position
		end
		nearby[index] = 0
	end

	-- One pass over the horde, an inner loop over at most four survivors — the
	-- opposite order costs a FindFirstChild per zombie per survivor.
	local infected = Registry.find("InfectedService")
	if infected and count > 0 then
		local radiusSquared = INTENSITY.ProximityRadius * INTENSITY.ProximityRadius
		local checkDormant = typeof(infected.isDormant) == "function"
		for _, model in infected:getAlive() do
			local part = model.PrimaryPart
			if not part then
				continue
			end
			--[[ A sleeper is not pressure until it wakes. Counted, a team
			     creeping past a nest of ten read as a team in contact and drove
			     the Director to a peak, and then a long lull, with nothing
			     having touched anyone. ]]
			if checkDormant and infected:isDormant(model) then
				continue
			end
			local position = part.Position
			for index = 1, count do
				local target = positions[index]
				if target then
					local delta = position - target
					if delta:Dot(delta) <= radiusSquared then
						nearby[index] += 1
					end
				end
			end
		end
	end

	local decay = INTENSITY.DecayPerSecond * dt
	local proximityStep = INTENSITY.ProximityWeight * dt
	local lowHealthStep = INTENSITY.LowHealthWeight * dt
	local hurtThreshold = GameConfig.Survivor.HurtThreshold

	local peak = 0
	for index = 1, count do
		local player = survivors[index]
		local value = (self._intensity[player] or 0) - decay + proximityStep * nearby[index]

		local effective = Attributes.get(player, Attributes.Player.Health, 0)
			+ Attributes.get(player, Attributes.Player.TempHealth, 0)
		if effective < hurtThreshold then
			value += lowHealthStep
		end

		value = math.clamp(value, 0, 1)
		self._intensity[player] = value
		if value > peak then
			peak = value
		end
	end

	-- The team's PEAK, not its average. Pacing follows whoever is having the
	-- worst time; averaging is how a Director ends up ignoring the one player
	-- being eaten because the other three are standing in a safe room.
	self._teamIntensity = peak
end

--[[
	How many survivors are down, and how many are still standing.

	Separate from the health read on purpose, and it is the fix for the single
	most-felt complaint about this Director: it went EASY the moment somebody was
	incapacitated. That fell out of the health fraction counting a downed player
	as zero — one of four down dragged the team read to 0.75, which is a quarter
	of the way to the bottom of the band, and the game answered the most dramatic
	moment in a round by sending fewer zombies.

	Going down is not the team being weak. It is the team being ONE PERSON SHORT
	for twenty seconds while somebody kneels in the open, and that is the tensest
	thing the game does. The Director's job there is to hold, not to help.

	Zero for both when SurvivorService cannot answer, which reads as "nobody is
	down" — the same optimistic failure as the health read below, and for the same
	reason: a missing service must never invent a crisis.
]]
function DirectorService:_rescueCounts(): (number, number)
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getRescueCounts) ~= "function" then
		return 0, 0
	end
	local ok, down, upright = pcall(survivors.getRescueCounts, survivors)
	if not ok or typeof(down) ~= "number" or typeof(upright) ~= "number" then
		return 0, 0
	end
	return down, upright
end

--[[ SurvivorService's 0-1 read on the team, or 1 when it cannot answer. Failing
     OPTIMISTIC is deliberate: a Director that reads a missing service as "this
     team is dying" would quietly halve every horde in the game.

     Counts UPRIGHT survivors only — see getRescueCounts above for why a downed
     one is not simply a survivor at zero health. ]]
function DirectorService:_teamHealthFraction(): number
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getTeamHealthFraction) ~= "function" then
		return 1
	end
	local ok, fraction = pcall(survivors.getTeamHealthFraction, survivors)
	if not ok or typeof(fraction) ~= "number" or fraction ~= fraction then
		return 1
	end
	return math.clamp(fraction, 0, 1)
end

--[[
	The band. See THE BAND in the header for the numbers and the reasoning.

	Two independent reads of "this team is in trouble", each normalised to 1 at
	the config's own line for it, and the Director follows whichever is worse.
	Kept as separate fields rather than folded immediately into one scalar
	because the special gate below needs the health read on its own.
]]
function DirectorService:_updatePressure()
	self._healthStress = math.clamp((1 - self:_teamHealthFraction()) / HEALTH_STRESS_SPAN, 0, 1)
	self._intensityStress = math.clamp(self._teamIntensity / math.max(INTENSITY.PeakThreshold, 1e-3), 0, 1)

	--[[
		A THIRD READ: how short-handed the team is.

		It exists because the health fraction now counts upright survivors only,
		and without this that change has a tail nobody wants. One healthy survivor
		with three teammates on the floor reads as a perfectly healthy team — a
		full 1.25, the maximum push, at the exact moment there is one person left
		to hold a room. The old code got that case right by accident, scoring the
		downed as zero health; this gets it right on purpose, and separately from
		what the standing survivors' health is doing.

		0 with nobody down, 1 with nobody up.
	]]
	local down, upright = self:_rescueCounts()
	local roster = down + upright
	self._shortStress = if roster > 0 then down / roster else 0

	local stress = math.max(self._healthStress, self._intensityStress, self._shortStress)
	local pressure = BAND_PUSH + (BAND_BACKOFF - BAND_PUSH) * stress

	--[[
		THE RESCUE, and it PINS rather than lifting.

		While somebody is down and the rescue is still winnable, the Director plays
		the wave exactly as written: no easing, and no pushing either. Both halves
		matter and only the first was the complaint.

		Easing was the bug — a quarter of the way to the bottom of the band the
		moment anybody went down, and into an outright "Relax" if it happened
		during a quiet stretch, so the tensest twenty seconds in the game were
		answered by switching the game off. Pushing would be the obvious
		overcorrection: a team that is one gun short does not need the horde grown
		as well, and a Director that piles on there turns every rescue into a wipe.

		Baseline is the honest answer. The wave schedule already knows how hard
		this wave is meant to be; a rescue is the moment to simply hold it.

		"Winnable" is at least as many on their feet as on the floor. Past that it
		is a wipe in progress rather than a rescue, and grinding one out is not
		tense, it is long — so the band comes back, with the short-handed read
		above now driving it, and the last survivor gets the room to try something.
	]]
	self._rescuing = down > 0 and upright > 0 and down <= upright
	if self._rescuing then
		pressure = RESCUE_BASELINE
	end

	self._pressure = pressure
end

--[[ Where inside the wave's band the Director currently sits. 1 is the wave's
     own baseline. Exposed for the debug overlay and for tests. ]]
function DirectorService:getPressure(): number
	return self._pressure
end

-- ════════════════════════════════════════════════════════════════════════════
--  Pacing
-- ════════════════════════════════════════════════════════════════════════════

function DirectorService:getPacingState(): string
	return self._state
end

--[[ Debug only. Skips every dwell rule, which is exactly what makes it useful
     for testing a horde and exactly what makes it wrong to call in gameplay. ]]
function DirectorService:forceState(state: string)
	if STATE[state] == nil then
		warn(string.format("[DirectorService] forceState(%q): not a pacing state", tostring(state)))
		return
	end
	self:_setState(state)
end

function DirectorService:_setState(newState: string)
	local previous = self._state
	if newState == previous then
		return
	end

	local now = self:_now()
	self._state = newState
	self._stateEnteredAt = now
	self._stateIntensity = self._teamIntensity

	-- The new state's spawnInterval applies immediately; inheriting the old
	-- state's countdown is how a horde ends up arriving during the lull.
	self._nextPopulationAt = now
	-- Population requests queued for the state we just left are stale. Panic,
	-- special and boss requests survive: they are events, not population.
	self:_dropQueued(SOURCE_POPULATION)

	setGameAttribute(Attributes.Game.PacingState, newState)
	broadcast(EVENT.Pacing, {
		state = newState,
		previous = previous,
		intensity = self._teamIntensity,
		-- Where inside the wave's band this state is being played. A music mix
		-- that reads only the state cannot tell a SustainPeak the Director is
		-- leaning into from one it is already backing out of.
		pressure = self._pressure,
		wave = self._budget.waveIndex,
		breather = self._budget.isBreather,
	})

	if newState == STATE.SustainPeak then
		broadcast(EVENT.HordeIncoming, { intensity = self._teamIntensity })
	elseif newState == STATE.Relax then
		broadcast(EVENT.Calm, nil)
	end
end

--[[
	The state machine.

	Minimums stop flicker, maximums stop a stall, and the intensity thresholds do
	everything in between. The one rule that overrides a minimum is crossing
	PeakThreshold: that is not flicker, that is the team being genuinely
	overwhelmed, and the Director owes them an acknowledgement of it.
]]
function DirectorService:_updatePacing(now: number)
	-- The wave has its own (THE SHAPE OF A WAVE, in the header).
	if self._shape and self._active then
		WaveShape.step(self, self._shape, now)
		return
	end
	--[[ Nothing is being paced in prep, on the scoreboard or in the lobby. The
	     dwell timers used to keep running there and walk an empty map from
	     Relax up to SustainPeak every two minutes, and the lobby's music is
	     the pacing cue, so the main menu played the horde drums on a loop.
	     setActive(true) takes it to BuildUp at the top of the next wave. ]]
	if not self._active then
		if self._state ~= STATE.Relax then
			self:_setState(STATE.Relax)
		end
		return
	end

	--[[ A breather is one. A hard wave used to leave the read so high that the calm after it was called a peak,
	     and with music that follows the state that is the drums over the medkit. ]]
	if self._budget.isBreather then
		self:_setState(STATE.Relax)
		return
	end

	local state = self._state
	local intensity = self._teamIntensity

	--[[ Not out of a fade that has not run its course. SustainPeak's maximum
	     hands over to PeakFade with the read often still above the threshold
	     (it saturates at 1.0 for any survivor with three bodies on them), and
	     this override put it straight back on the next tick with a fresh
	     timer, so the maximum never ended a peak and a team in contact was held
	     at the peak's 46 bodies until the breather. A fade now gets its whole
	     window before a read that is still high can call another peak. ]]
	local fadeWindow = PACING[STATE.PeakFade]
	local fading = state == STATE.PeakFade
		and fadeWindow ~= nil
		and now - self._stateEnteredAt < fadeWindow.max
	if intensity >= INTENSITY.PeakThreshold and state ~= STATE.SustainPeak and not fading then
		self:_setState(STATE.SustainPeak)
		return
	end

	--[[
		AND NO LULL OVER A RESCUE.

		The band decides how many bodies; this decides what the round is CALLED,
		which drives the music mix, the callouts and the special interval. Relax
		asks for FOUR common infected on a six-second interval — a "Relax"
		announced while a teammate is bleeding out is the Director stopping the
		game during the twenty seconds it should least be stopped, and it is the
		half of "the Director plays easy when somebody is down" that the pressure
		floor alone would not have fixed.

		ABOVE the dwell minimum, alongside the PeakThreshold override, and for the
		same reason that one is: Relax's minimum is twenty-two seconds and a whole
		down-and-revive is over inside that. A rule that only applied after the
		minimum would be a rule that never fired.

		It only refuses a lull; it does not promote anything. BuildUp is where a
		round that has something to do sits, and the ordinary rules take it from
		there.
	]]
	if self._rescuing and state == STATE.Relax then
		self:_setState(STATE.BuildUp)
		return
	end

	local window = PACING[state]
	if not window then
		return
	end
	local elapsed = now - self._stateEnteredAt
	if elapsed < window.min then
		return
	end

	if state == STATE.Relax then
		-- Relax ends when the team has actually recovered, or when they have had
		-- as long as anyone gets to stand still.
		if intensity <= INTENSITY.RelaxThreshold or elapsed >= window.max then
			self:_setState(STATE.BuildUp)
		end
	elseif state == STATE.BuildUp then
		-- Rising intensity promotes this through the PeakThreshold check above;
		-- the maximum is here for the team that clears everything instantly and
		-- would otherwise trickle forever.
		if elapsed >= window.max then
			self:_setState(STATE.SustainPeak)
		end
	elseif state == STATE.SustainPeak then
		if intensity < INTENSITY.PeakThreshold or elapsed >= window.max then
			self:_setState(STATE.PeakFade)
		end
	elseif state == STATE.PeakFade then
		if intensity < INTENSITY.RelaxThreshold and not self._rescuing then
			self:_setState(STATE.Relax)
		elseif elapsed >= window.max and (intensity >= self._stateIntensity or self._rescuing) then
			-- The maximum does NOT force a lull. PeakFade only ends into Relax
			-- once intensity is genuinely under RelaxThreshold; the alternative
			-- is a "calm" state announced over a team still being chewed on.
			-- What the maximum catches is a fade that is not fading — intensity
			-- no lower than when the fade began — which means the fight never
			-- actually ended and the honest answer is to build back up.
			self:_setState(STATE.BuildUp)
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Population
-- ════════════════════════════════════════════════════════════════════════════

--[[
	The population plan in force.

	A breather has none: nobody is sent, and what is left of the wave is what there
	is. It used to borrow Relax's four bodies for everybody, and for one player
	alone the calm after wave 1 was busier than the wave. It is the same calm after
	wave 1 and before the finale, so that a team knows it for what it is.
]]
function DirectorService:_plan()
	if self._budget.isBreather then
		return POPULATION[STATE.Relax]
	end
	return POPULATION[self._state]
end

function DirectorService:_populationTarget(): number
	local plan = self:_plan()
	if not plan then
		return 0
	end
	local scale = HardnessConfig.current().populationScale * self._pressure
	if not self._budget.isBreather then
		scale *= self._budget.populationScale
	end
	--[[ The round's temperament and the slow skill read lean the number inside
	     the wave's ceiling. Applied last and still clamped, so no personality can
	     push the horde past what the wave allows — the lean is in where you sit
	     inside the budget, never in the budget itself. ]]
	scale *= temperamentScale("population")
	return math.clamp(math.floor(plan.target * scale + 0.5), 0, COMMON_CEILING)
end

--[[ Seconds between batches. The same pressure scalar that thins the horde
     stretches the gaps between what is left of it, so backing off is felt twice
     — floored at the tick rate, below which an interval means nothing. ]]
function DirectorService:_spawnInterval(plan): number
	local rate = self._pressure
	if not self._budget.isBreather then
		rate *= self._budget.spawnRateScale
	end
	rate *= temperamentScale("spawnRate")
	return math.max(plan.spawnInterval / math.max(rate, 1e-3), TICK_INTERVAL)
end

function DirectorService:_updatePopulation(now: number)
	local plan = self:_plan()
	if not plan or now < self._nextPopulationAt or self._budget.isBreather or self:isHushed() then
		return
	end
	if self._shape then
		WaveShape.send(self, self._shape, now)
		return
	end
	self._nextPopulationAt = now + self:_spawnInterval(plan)

	local infected = Registry.find("InfectedService")
	if not infected then
		return
	end

	-- Only commons count against the population target. Specials and bosses have
	-- their own budgets and must never squeeze the horde out of the room.
	--[[ Sleepers are not part of the horde being paced. Counted, a nest of ten
	     would have thinned the active fight by ten for as long as it slept,
	     which is a quieter wave rather than a frightening one. Woken, they are
	     Commons like any other and the trickle waits for the count to fall. ]]
	local dormant = if typeof(infected.getDormantCount) == "function" then infected:getDormantCount() else 0
	local alive = math.max(infected:getCount(Enums.Infected.Common) - dormant, 0)
	local deficit = self:_populationTarget() - alive - self:_queuedCount(SOURCE_POPULATION)
	if deficit <= 0 then
		return
	end

	--[[ Burstiness reshapes the batch without changing the target: a Patient
	     Director holds several batches back and sends them as one wall, a
	     Relentless one sends a thinner stream that never stops. Same total
	     population either way, and the difference between them is most of what
	     separates "busy" from "frightening". ]]
	local temperament = Registry.find("DirectorTemperament")
	local batch = plan.batchSize
	local flank = false
	if temperament then
		batch = math.max(1, math.floor(batch * temperament:getBurstScale() + 0.5))
		--[[ Decided ONCE for the whole batch. A batch split between in front and
		     behind is not a pincer, it is noise — the point of a flank is that
		     the whole group comes from somewhere the team was not watching. ]]
		flank = temperament:shouldFlank()
	end

	for _ = 1, math.min(batch, deficit) do
		self:_enqueue(SOURCE_POPULATION, Enums.Infected.Common, nil, nil, flank)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Specials
-- ════════════════════════════════════════════════════════════════════════════

--[[ The wave names the interval; the config still owns how much it wanders. ]]
function DirectorService:_rollSpecialInterval(): number
	local base = self._budget.specialInterval * temperamentScale("specialInterval")
	return math.max(1, base + random:NextNumber(-1, 1) * base * SPECIAL_JITTER_FRACTION)
end

--[[ Pacing scales the WAIT, not the roll, so a state change is felt immediately
     rather than at the next reroll: drop into Relax mid-countdown and the next
     special is pushed out, climb into a peak and it arrives sooner. Pressure
     rides on top of that — the same scalar that thins the horde stretches the
     wait, so at the bottom of the band wave 10's 24s becomes 53s. ]]
function DirectorService:_specialIntervalMultiplier(): number
	local multiplier = HardnessConfig.current().specialInterval
	if self._state == STATE.Relax then
		multiplier *= SPECIALS.RelaxMultiplier
	elseif self._state == STATE.SustainPeak then
		multiplier *= SPECIALS.PeakMultiplier
	end
	if self._shape then
		local waits = DirectorConfig.WaveShape.SpecialWait
		multiplier *= waits[math.clamp(self._budget.headcount or 4, 1, #waits)]
	end
	return multiplier / math.max(self._pressure, 1e-3)
end

--[[
	Whether a NEW special may be requested at all.

	Health is a hard gate and intensity is only a soft one, and the asymmetry is
	about what each signal actually measures.

	Intensity is a few-seconds read dominated by ProximityWeight: 0.020/s per
	infected inside 30 studs against a 0.055/s decay, so any survivor with three
	or more bodies on them saturates at 1.0 and STAYS there for as long as the
	horde is in contact — which during waves 5-7 is most of the wave, by design.
	Hanging a binary "no specials" on that would mean the maxSpecialsAlive budget
	those waves are built around never spends at all. So intensity buys relief
	continuously instead, through the band: fewer commons, longer gaps, and a
	special wait stretched by the same factor.

	Team health does not saturate — it only falls when the team is genuinely
	losing — so it is the signal that gets to stop specials outright. A team
	averaging the game's own hurt threshold is not sent one more thing.

	The timer keeps running while suppressed, because _updateSpecials only
	charges _lastSpecialAt on a successful request. Clawing your way back over
	the threshold and immediately hearing a Hunter is the correct beat.
]]
function DirectorService:_specialsAllowed(): boolean
	if self._budget.isBreather or self._budget.maxSpecialsAlive <= 0 then
		return false
	end
	--[[ And nobody left standing closes it too, which the health read alone no
	     longer does: it counts UPRIGHT survivors, and a team with none of those
	     reports a perfectly healthy 1. A Hunter sent at four people already on
	     the floor is not tension, it is a loading screen with extra steps. ]]
	return self._healthStress < 1 and self._shortStress < 1
end

function DirectorService:_aliveSpecials(): number
	local infected = Registry.find("InfectedService")
	if not infected then
		return 0
	end
	local total = 0
	for _, id in SPECIAL_IDS do
		total += infected:getCount(id)
	end
	return total
end

--[[ Whether a special who HOLDS somebody may be sent now. Not before the wave this headcount says; and never at
     somebody alone while another one is there, or was a moment ago (GameModeConfig.Alone, HolderGap). ]]
function DirectorService:_mayHold(): boolean
	if self._waveMode and self._budget.waveIndex < self:_crew().holdersFrom then
		return false
	end
	local gap = GameModeConfig.Alone.HolderGap
	if gap <= 0 or not self:isAlone() then
		return true
	end
	local infected = Registry.find("InfectedService")
	if infected then
		for kind in HOLDS do
			if infected:getCount(kind) > 0 then
				return false
			end
		end
	end
	return self:_now() - self._holderAt >= gap
end

--[[
	Picks a special, weighted by the inverse of its spawnCost: the config already
	says what each one is worth, so a Charger at 28 turns up less often than a
	Jockey at 22 without a second table of weights to keep in agreement with the
	first.
]]
function DirectorService:_pickSpecial(): string?
	local infected = Registry.find("InfectedService")

	local total = 0
	local weights = {}
	local holding = self:_mayHold()
	for _, id in SPECIAL_IDS do
		local definition = InfectedConfig.get(id)
		if not definition or (HOLDS[id] and not holding) then
			continue
		end
		-- One that holds you until a friend comes, where nobody has a friend.
		if Rivals.isOn() and EveryManConfig.NoSpecials[id] then
			continue
		end
		--[[ The roster's ceiling, or the modifier's. EXPLODER INVASION lets five
		     Boomers be alive against the config's two, and this is the test that
		     would otherwise keep picking the third one and having
		     InfectedService refuse it. ]]
		local ceiling = ModifierConfig.maxAliveFor(Workspace, id, definition.maxAlive)
		if infected and infected:getCount(id) >= ceiling then
			continue
		end
		--[[ And the modifier's thumb on the scale. A weight rather than a
		     replacement, so EXPLODER INVASION is a round where Boomers dominate
		     rather than a round with only Boomers in it — the other five still
		     turn up, and a team that has stopped expecting a Hunter is a team a
		     Hunter kills. ]]
		local weight = ModifierConfig.specialWeightScale(Workspace, id) / math.max(definition.spawnCost, 1)
		if id == self._lastSpecialKind then
			weight *= SPECIALS.SameAgain
		end
		total += weight
		table.insert(weights, { id = id, weight = weight })
	end
	if total <= 0 then
		return nil
	end

	local roll = random:NextNumber() * total
	for _, entry in weights do
		roll -= entry.weight
		if roll <= 0 then
			return entry.id
		end
	end
	return weights[#weights].id
end

function DirectorService:_updateSpecials(now: number)
	-- One who is up counts until he is gone, whoever sent him.
	if self:isAlone() then
		local infected = Registry.find("InfectedService")
		for kind in HOLDS do
			if infected and infected:getCount(kind) > 0 then
				self._holderAt = now
			end
		end
	end
	if not self:_specialsAllowed() or self:isHushed() then
		return
	end

	local sinceLast = now - self._lastSpecialAt
	--[[ The least gap is a full team's, and late waves sit on it: a bigger team
	     would have got no more specials than four players do. ]]
	if sinceLast < SPECIALS.MinIntervalBetweenAny / math.max(self:_crew().specialPace, 1) then
		return
	end
	-- And how good this team is (Round/TeamForm): a special is another thing to somebody who hardly hits.
	local wait = self:_specialIntervalMultiplier() / TeamForm.special("Come")
	local most = math.max(math.floor(self._budget.maxSpecialsAlive * TeamForm.special("Alive") + 0.5), 1)
	if Workspace:GetAttribute(Attributes.Game.TankActive) == true then
		wait *= SPECIALS.WithBossWait
		most = math.floor(most * SPECIALS.WithBoss)
	end
	if sinceLast < self._specialRoll * wait then
		return
	end
	if self:_aliveSpecials() >= most then
		return
	end
	--[[ MinFlowBeforeFirst is a campaign rule — it stops a special landing in the
	     first corridor of a map. In wave mode the schedule already owns that
	     (wave 1 asks for zero specials), and an arena with no FlowNodes reports a
	     flow of 0 forever, which would silence specials for the entire round. ]]
	if
		not self._waveMode
		and self._specialsSpawned == 0
		and self:_survivorFlow() < SPECIALS.MinFlowBeforeFirst
	then
		return
	end

	local kind = self:_pickSpecial()
	if not kind then
		return
	end
	self._lastSpecialKind = kind
	if self:_enqueue(SOURCE_SPECIAL, kind, nil, nil) then
		-- Charged at the request, not at the rig: a special that cannot be
		-- placed still costs its slot, otherwise a starved placement search
		-- turns into three specials arriving the instant one gets through.
		self._lastSpecialAt = now
		self._specialRoll = self:_rollSpecialInterval()
		if HOLDS[kind] then
			self._holderAt = now
		end

		--[[ Coordinated pairs. One special at a time is answerable by one
		     survivor turning around; two at once forces the team to split its
		     attention, which is the difference between an inconvenience and a
		     genuine problem. Still bounded by maxSpecialsAlive, so a pair can
		     never exceed what the wave allowed — it only spends the budget in
		     one moment instead of two. ]]
		local temperament = Registry.find("DirectorTemperament")
		if
			temperament
			and temperament:shouldPairSpecials(if self._waveMode then self._budget.waveIndex else 0)
		then
			if self:_aliveSpecials() + 1 < most then
				local partner = self:_pickSpecial()
				if partner then
					self._lastSpecialKind = partner
					self:_enqueue(SOURCE_SPECIAL, partner, nil, nil)
				end
			end
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Bosses
--
--  In WAVE MODE, RoundService releases them: wave 5 is a Tank, wave 8 a Witch,
--  wave 11 another Tank, and wave 15 an Apex Tank; it calls releaseBoss at the
--  top of each and passes the wave's own bossTier through. The flow
--  scheduler below is the campaign model and is switched off the moment a wave
--  budget arrives — a Tank that shows up twice, once on schedule and once by
--  flow, is the worst possible bug to ship.
--
--  What does NOT change is HOW one is placed. A boss goes through exactly the
--  same SpawnPlacement rules as a Common — the distance band, every survivor's
--  view cone, a line-of-sight ray, ground and headroom — with an FL_BossZone
--  preferred when the map offers one. A Tank materialising inside somebody's
--  field of view destroys the illusion for the rest of the round; a Tank
--  arriving four seconds late destroys nothing at all.
-- ════════════════════════════════════════════════════════════════════════════

function DirectorService:_survivorFlow(): number
	local level = Registry.find("LevelService")
	if not level or typeof(level.getSurvivorFlow) ~= "function" then
		return 0
	end
	local ok, flow = pcall(level.getSurvivorFlow, level)
	if ok and typeof(flow) == "number" then
		return flow
	end
	return 0
end

--[[ The next FL_BossZone the team has not passed yet, so a Tank arrives in the
     arena the level designer built for it rather than in the corridor before
     it. Returns nil when the map has no zones; placement then falls back to the
     ordinary spawn rules, which is still a legal Tank. ]]
function DirectorService:_pickBossZone(teamFlow: number): BasePart?
	local level = Registry.find("LevelService")
	local canFlow = level ~= nil and typeof(level.getFlowDistance) == "function"

	local best: BasePart? = nil
	local bestScore = math.huge
	for _, zone in CollectionService:GetTagged("FL_BossZone") do
		if not zone:IsA("BasePart") or not zone:IsDescendantOf(Workspace) then
			continue
		end
		local score
		if canFlow then
			local ok, flow = pcall(level.getFlowDistance, level, zone.Position)
			if not ok or typeof(flow) ~= "number" then
				continue
			end
			-- Ahead of the team wins; behind them is a fallback, ranked worse
			-- the further back it is.
			local ahead = flow - teamFlow
			score = if ahead >= 0 then ahead else math.abs(ahead) * 4
		else
			score = random:NextNumber()
		end
		if score < bestScore then
			bestScore = score
			best = zone
		end
	end
	return best
end

function DirectorService:_updateBosses(now: number)
	-- RoundService owns boss releases as soon as one exists. See the section
	-- header: two schedulers for one Tank is two Tanks.
	if self._waveMode then
		return
	end

	local flow = self:_survivorFlow()
	if flow <= 0 then
		return
	end

	local infected = Registry.find("InfectedService")
	if not infected then
		return
	end

	-- One boss request in flight at a time, and a breather after a failed
	-- placement so a Tank that currently has nowhere to stand does not re-run
	-- the search every single tick.
	if self:_queuedCount(SOURCE_BOSS) > 0 or now < self._bossRetryAt then
		return
	end

	if flow >= self._nextTankFlow then
		-- A Tank on a team of one is not a set piece, it is an execution, and a
		-- second Tank on top of the first is not either. An opportunity the team
		-- is in no state to receive is PASSED, not held: holding it means the
		-- Tank arrives the instant somebody finishes a revive, which is the
		-- cheapest beat in the game.
		if
			#self._survivors >= BOSSES.MinSurvivorsAliveForTank
			and infected:getCount(Enums.Infected.Tank) == 0
		then
			self:_enqueueBoss(Enums.Infected.Tank, flow)
			return
		end
		self:_rerollBossFlow(Enums.Infected.Tank)
	end

	if flow >= self._nextWitchFlow then
		if infected:getCount(Enums.Infected.Witch) == 0 then
			self:_enqueueBoss(Enums.Infected.Witch, flow)
		else
			self:_rerollBossFlow(Enums.Infected.Witch)
		end
	end
end

--[[
	Rolls the next opportunity for a boss that has just been placed.

	Measured from where the team is standing NOW rather than added to the old
	threshold: a team that skipped a long stretch of map — a lift, a fall, a
	checkpoint — would otherwise burn several Tank opportunities in one second
	and then walk half a level with nothing behind them.
]]
function DirectorService:_rerollBossFlow(kind: string)
	local flow = self:_survivorFlow()
	if kind == Enums.Infected.Tank then
		self._nextTankFlow = flow + rollFlowInterval(BOSSES.TankFlowInterval, BOSSES.TankFlowJitter)
	elseif kind == Enums.Infected.Witch then
		self._nextWitchFlow = flow + rollFlowInterval(BOSSES.WitchFlowInterval, BOSSES.WitchFlowJitter)
	end
end

--[[ Where a boss search should be centred: the best FL_BossZone if the map has
     one, otherwise nothing, which leaves the ordinary team-relative rules — and
     that is still a perfectly legal Tank. ]]
function DirectorService:_bossAnchor(flow: number): (Vector3?, number?)
	--[[ With everybody somewhere else somebody nearly always sees the arena, and an announced boss
	     never came. Near anybody, out of sight, will do: there is no team to put it ahead of. ]]
	if Rivals.isOn() then
		return nil, nil
	end
	local zone = self:_pickBossZone(flow)
	if not zone then
		return nil, nil
	end
	--[[ The zone's own footprint is the radius. It used to be floored at the
	     survivor minimum, which is also where an anchored ring starts, so any
	     zone up to 90 studs across was sampled on one 45-stud circle around its
	     centre, mostly outside the arena, and never inside it. Boss searches
	     now start their ring at the centre (see _placeFor), and the survivor
	     minimum and the sight rule still decide where a boss may stand. ]]
	local extent = math.max(zone.Size.X, zone.Size.Z) * 0.5
	return zone.Position, math.max(extent, 1)
end

function DirectorService:_enqueueBoss(kind: string, flow: number, elite: string?)
	local anchor, radius = self:_bossAnchor(flow)
	self:_enqueue(SOURCE_BOSS, kind, anchor, radius, nil, elite)
end

--[[
	Releases one boss NOW, returning the model, or nil when there is nowhere
	legal to stand it right now.

	This is RoundService's entry point at the top of a wave whose definition
	lists a boss. Placement is synchronous rather than queued because the caller
	is announcing the wave in the same breath and a Tank that arrives a full
	spawn-queue drain later has already missed its cue.

	A nil return is "not yet", not "never": the request is handed to the ordinary
	spawn queue on the way out, so the boss still arrives as soon as the team's
	sight lines move. Callers should treat nil as informational and MUST NOT
	retry — a retry loop on top of this is how you get four Tanks.
]]
--[[ `elite` is an InfectedConfig.EliteTiers id or nil, straight off the wave
     definition's `bossTier`. It is passed through unchecked: InfectedService
     treats an unknown id as no modifier, which is the right failure — a typo in
     a wave costs an ordinary Tank, not a round with no boss in it. ]]
function DirectorService:releaseBoss(kind: string, elite: string?): Model?
	if not self._queue then
		warn("[DirectorService] releaseBoss before init(); call it from start() or later")
		return nil
	end
	if typeof(kind) ~= "string" or not InfectedConfig.get(kind) then
		warn(string.format("[DirectorService] releaseBoss(%q): no such infected kind", tostring(kind)))
		return nil
	end

	local infected = Registry.find("InfectedService")
	if not infected then
		warn("[DirectorService] releaseBoss: InfectedService is not registered")
		return nil
	end

	-- Nobody was told of her, so with as many of them out there as may be she does not wait for one to fall.
	if kind == Enums.Infected.Witch and infected:getCount(kind) >= InfectedConfig.get(kind).maxAlive then
		return nil
	end

	-- Called from outside the tick, so the survivor snapshot the placement rules
	-- read may be up to an eighth of a second stale — long enough for somebody to
	-- have turned around, which is the one thing this search exists to catch.
	self:_refreshSurvivors()

	local now = self:_now()
	if kind == Enums.Infected.Witch then
		self._witchHidesUntil = now + WITCH_HIDES
	end
	local anchor, radius = self:_bossAnchor(self:_survivorFlow())

	--[[ Nobody has a character this instant. That is not "no boss this wave" —
	     it is a frame during a respawn, and RoundService has already announced
	     the thing. Placement needs a survivor to measure sight lines against, so
	     it cannot happen NOW; it can happen in a moment, which is exactly what
	     the queue is for. ]]
	if #self._characters == 0 then
		self._bossRetryAt = now + BOSS_RETRY_INTERVAL
		self:_enqueue(SOURCE_BOSS, kind, anchor, radius, nil, elite)
		return nil
	end
	local position, failure =
		self:_placeFor({ source = SOURCE_BOSS, kind = kind, anchor = anchor, radius = radius }, now)

	if not position then
		-- A placement failure fixes itself the moment somebody turns around, so
		-- this one goes to the ordinary queue and the boss still arrives.
		self._starved += 1
		self._starvedReason = failure or "unknown"
		self:_tallyStarve(failure)
		self:_enqueue(SOURCE_BOSS, kind, anchor, radius, nil, elite)
		return nil
	end

	local model = infected:spawn(kind, position, nil, elite)
	if not model then
		--[[ Not a placement problem. Two different things land here and they need
		     opposite answers, which the old code did not separate:

		       * THE ROSTER IS FULL. maxAlive for this kind is already met — a
		         Tank from the previous wave is still standing, or an EXPLODER
		         INVASION-style modifier lowered the ceiling. That is TRANSIENT.
		         It resolves the moment the team kills what is already out there,
		         and dropping the request means the wave announced a Tank and the
		         team never got one. Queue it.

		       * THE RIG COULD NOT BE BUILT. PlaceholderFactory failed, or gave
		         back something with no Humanoid. Waiting does not fix that, and
		         a queued retry would re-run a placement search forever, so it is
		         dropped loudly and stays dropped.

		     Told apart by asking whether anything of this kind is actually alive:
		     a refusal with a live roster is the ceiling, a refusal with an empty
		     one is the factory. ]]
		local alive = infected:getCount(kind)
		if alive > 0 then
			self._bossRetryAt = now + BOSS_RETRY_INTERVAL
			self:_enqueue(SOURCE_BOSS, kind, anchor, radius, nil, elite)
			return nil
		end
		warn(
			string.format(
				"[DirectorService] releaseBoss(%q): InfectedService refused the spawn with none "
					.. "alive, so this is a rig failure rather than the maxAlive ceiling — "
					.. "the wave's boss is dropped",
				kind
			)
		)
		return nil
	end

	broadcast(EVENT.Boss, { kind = kind, position = position })
	-- A boss the team has to stand and fight IS the peak by definition; a Witch
	-- is a hazard it can choose to walk around, so she does not move the pacing
	-- state. See InfectedConfig.PeakBosses. Nor does any of them while the wave has
	-- a shape: he comes at the top of it, and the quiet is what he walks in through.
	if InfectedConfig.PeakBosses[kind] and not self._shape then
		self:_setState(STATE.SustainPeak)
	end
	return model
end

-- ════════════════════════════════════════════════════════════════════════════
--  Panic events
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Runs a bounded crescendo of waves at a position, on top of whatever the
	Director is already doing. An alarmed door, a lift, a car alarm, a startled
	Witch, a failed keypad, a surge event — see the callers of this method.

	It MERGES rather than stacks, because several of those can land at once and
	genuinely do: a team that trips an alarmed door while a Witch is already up
	would otherwise get two full crescendos on top of each other, which is twice
	the horde the design asks for and reads as the game breaking rather than as
	the team having made two mistakes.

	Wave mode does not schedule these; they are player- and map-triggered, and a
	panic event a player caused during a breather is a panic event they earned.
]]
--[[ `lead` is how many seconds pass before the first of them sets out: a horde that is announced has to be heard
     coming. Nothing for one the players set off themselves, which starts at once. ]]
function DirectorService:triggerPanicEvent(position: Vector3, waves: number?, lead: number?)
	if not self._panic or typeof(position) ~= "Vector3" then
		return
	end
	local requested = math.clamp(math.floor(tonumber(waves) or PANIC.WaveCount), 1, PANIC.WaveCount)
	local now = self:_now()
	local panic = self._panic

	panic.position = position
	panic.endsAt = now + PANIC.Duration
	if panic.active then
		panic.wavesLeft = math.min(math.max(panic.wavesLeft, requested), PANIC.WaveCount)
		return
	end

	panic.active = true
	panic.wavesLeft = requested
	panic.nextWaveAt = now + math.clamp(tonumber(lead) or 0, 0, 20)

	panic.toldAt = nil
	panic.hunts = false
	if panic.nextWaveAt <= now then
		self:_tellPanic()
	end
end

--[[ A panic event IS the peak. Announcing it while the pacing state still says Relax would leave the music calm over
     the loudest thing in the map. With a lead it is told when the first of them sets out, not when somebody only
     said that they would. In a breather the state stays what it is; the drums come all the same, by the event. ]]
function DirectorService:_tellPanic()
	local panic = self._panic
	panic.toldAt = self:_now()
	if not self._budget.isBreather then
		self:_setState(STATE.SustainPeak)
	end
	broadcast(EVENT.Panic, { position = panic.position, waves = panic.wavesLeft })
end

--[[ The crowd of the panic that has just been called goes for the team, wherever it was put down. For the frights that
     promise one (Events/ZombieSurge, Events/Caller): of twenty called to a place, two had come after twenty seconds.
     A light tower's crowd and the loot room's come from round about as they always have, and are not harder for this. ]]
function DirectorService:huntWithPanic()
	self._panic.hunts = true
end

-- Whether a panic event is under way, from the moment it is called.
function DirectorService:isPanicking(): boolean
	return self._panic.active
end

--[[
	A few bodies from around one place, for a moment that is no wave: something behind a door, lamps going out one by
	one toward the team, whatever heard that alarm. They go through the queue like everything else, so a frame never
	builds more than it does for the horde, a special keeps to the wave's own ceiling, and Calm drops them too. With a
	`radius` of 30 or less they come out of that very place, for somebody who has just heard something in there.
	Returns how many were asked for; they stand there within a second or two, out of everybody's sight.
]]
function DirectorService:sendFrom(position: Vector3, kind: string, count: number, radius: number?): number
	if typeof(position) ~= "Vector3" or not InfectedConfig.get(kind) or not self:isActive() then
		return 0
	end
	local special = kind ~= Enums.Infected.Common
	if HOLDS[kind] then
		-- An event's Hunter goes by the same rule as a wave's, where there is nobody to shoot him off.
		if GameModeConfig.Alone.HolderGap > 0 and self:isAlone() and not self:_mayHold() then
			return 0
		end
		self._holderAt = self:_now()
	end
	local wanted = math.clamp(math.floor(tonumber(count) or 0), 0, 12)
	if special then
		wanted = math.clamp(self._budget.maxSpecialsAlive - self:_aliveSpecials(), 0, wanted)
	end
	local sent = 0
	for _ = 1, wanted do
		if
			not self:_enqueue(if special then SOURCE_SPECIAL else SOURCE_EVENT, kind, position, radius or 60)
		then
			break
		end
		sent += 1
	end
	return sent
end

--[[
	Silence. For `seconds` nobody new is sent, neither horde nor special, and the screens are told until when
	(Attributes.Game.HushUntil), so that the music can hold its breath with it. An end time and not a switch: whatever
	asked for it may be gone before it is over, and a silence nobody ends would be a round without an enemy.
]]
function DirectorService:hush(seconds: number)
	local wanted = Workspace:GetServerTimeNow() + math.clamp(tonumber(seconds) or 0, 0, 20)
	if wanted > (Attributes.get(Workspace, Attributes.Game.HushUntil, 0) or 0) then
		Attributes.set(Workspace, Attributes.Game.HushUntil, wanted)
	end
end

function DirectorService:isHushed(): boolean
	return Workspace:GetServerTimeNow() < (Attributes.get(Workspace, Attributes.Game.HushUntil, 0) or 0)
end

--[[
	The wave that begins now gets a shape (Director/WaveShape). RoundService calls this right after the wave's budget,
	in Classic and Campaign only, and with that says which modes have one: `seconds` the wave lasts, its own `shape`
	from GameModeConfig.Waves if it has one, whether it is one of Campaign's three last, and how many times as long as
	Classic's it is (`longer`), so that both get the same number of walls. It is over with the wave: the next breather,
	the round's end or the next call.
]]
function DirectorService:beginShape(seconds: number, row: any?, finale: boolean?, longer: number?)
	if not self._active or (self._budget.populationScale or 0) <= 0 then
		return
	end
	local now = self:_now()
	if finale then
		-- Whatever peace the last light bought is over: the mast is louder.
		Attributes.set(Workspace, Attributes.Game.HushUntil, 0)
	end
	-- A noise in the breather's last seconds: they are on their way already.
	local called = now - self._wallCalledAt < DirectorConfig.WaveShape.CalledFor
	local crew = self._budget.headcount or 4
	self._shape =
		WaveShape.begin(self._budget.waveIndex, now, seconds, row, finale == true, called, crew, longer or 1)
end

--[[ Which part of its shape the wave is in, "Stalk", "Warn", "Surge", "Clear" or "Lull", or nil where there is no
     shape. For whoever wants a moment of their own and has to know whose moment this is. ]]
function DirectorService:getWaveStep(): string?
	return if self._shape then self._shape.step else nil
end

-- The shape itself, to be read and not written (server/Events/Moment), or nil.
function DirectorService:getShape(): WaveShape.Shape?
	return self._shape
end

--[[ A light tower came on: nobody new for a while, and the wave's next wall waits behind it. Not in Campaign's last
     three waves, where nothing buys anybody time. ]]
function DirectorService:calmFor(seconds: number)
	local shape = self._shape
	if shape and shape.finale then
		return
	elseif shape then
		shape.called = false -- the noise it was called for is over
	end
	self:hush(seconds)
end

--[[ Somebody made a noise: the wave's own wall comes now and not when its time comes. It is the same wall, brought
     forward, unless the wave had none left to come. In a breather the next wave opens with it. `fake` is for looking at
     a false alarm (TestSwitches). ]]
function DirectorService:callSurge(fake: boolean?)
	local shape = self._shape
	if not shape then
		self._wallCalledAt = self:_now()
	elseif not shape.finale and shape.step ~= "Warn" and shape.step ~= "Surge" then
		shape.walls = math.max(shape.walls, 1)
		shape.called = true
		shape.lie = fake == true
	end
end

-- The howl went up (WaveShape), said to the screens and to the server.
function DirectorService:warnOfSurge(position: Vector3, side: Vector3?, seconds: number, fake: boolean)
	broadcast(EVENT.SurgeWarning, {
		wave = self._budget.waveIndex,
		position = position,
		side = side,
		seconds = seconds,
	})
	self.surgeWarned:fire(position, side, seconds, fake)
end

-- Where the nearest of the living stands, or nil when nobody is.
function DirectorService:getNearest(position: Vector3?): Vector3?
	local where, best = nil, math.huge
	if position then
		for _, at in self._positions do
			local far = (at - position).Magnitude
			if far < best then
				where, best = at, far
			end
		end
	end
	return where
end

-- The middle of whoever is alive, or nil when nobody is.
function DirectorService:getTeamCentre(): Vector3?
	local total, count = Vector3.zero, 0
	for _, position in self._positions do
		total += position
		count += 1
	end
	return if count > 0 then total / count else nil
end

--[[ How hard a wall leans on this team just now, about 1: the band's pressure, the round's temperament and the slow
     read of how good they are, the three that thinned and thickened the drip. ]]
function DirectorService:getLean(): number
	return self._pressure * temperamentScale("population") * math.sqrt(temperamentScale("spawnRate"))
end

-- Somebody is down, or the team is nearly as hurt as the game's own word for hurt: no moment for another wall.
function DirectorService:isTeamStruggling(): boolean
	local hurtAt = if self:isAlone() then GameModeConfig.Alone.HurtAt else DirectorConfig.WaveShape.HurtAt
	if self._shortStress > 0 or self._healthStress >= hurtAt then
		return true
	end
	-- Or something has hold of one of them, or had a moment ago: the next wall gives the others that long.
	local survivors = Registry.find("SurvivorService")
	return survivors ~= nil
		and typeof(survivors.isAnybodyHeld) == "function"
		and survivors:isAnybodyHeld(GameConfig.HeldGrace)
end

-- Whether the wave that is running is somebody's who has nobody with them.
function DirectorService:isAlone(): boolean
	return self._budget.headcount == 1
end

-- What this many players get of everything a full team would. Four, outside a wave round.
function DirectorService:_crew(): GameModeConfig.HeadcountRow
	return GameModeConfig.headcountRow(self._budget.headcount or 4)
end

function DirectorService:_updatePanic(now: number)
	local panic = self._panic
	if not panic.active then
		return
	end
	if now >= panic.endsAt or panic.wavesLeft <= 0 then
		panic.active = false
		return
	end
	if now < panic.nextWaveAt then
		return
	end

	if not panic.toldAt then
		self:_tellPanic()
	end
	panic.wavesLeft -= 1
	panic.nextWaveAt = now + PANIC.WaveInterval

	-- By the crew too: twenty-two at once is a wave for four and the end of one alone.
	local scaled = math.max(
		1,
		math.floor(PANIC.WaveSize * HardnessConfig.current().populationScale * self:_crew().population + 0.5)
	)
	if self:isAlone() then
		local infected = Registry.find("InfectedService")
		local up = if infected
			then infected:getCount(Enums.Infected.Common) - infected:getDormantCount()
			else 0
		scaled = math.min(scaled, PANIC.MostUpAlone - up - self:_queuedCount(SOURCE_PANIC))
	end
	for _ = 1, scaled do
		if not self:_enqueue(SOURCE_PANIC, Enums.Infected.Common, panic.position, PANIC.SpawnRadius) then
			break
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Spawn queue
--
--  Every spawn in the game goes through here, and it drains at a fixed small
--  rate per tick. That is the only thing standing between "the horde arrives"
--  and "the server builds 46 rigs in one frame".
-- ════════════════════════════════════════════════════════════════════════════

function DirectorService:_enqueue(
	source: string,
	kind: string,
	anchor: Vector3?,
	radius: number?,
	flank: boolean?,
	elite: string?
): boolean
	if self._queueTail - self._queueHead + 1 >= MAX_QUEUED_SPAWNS then
		self._dropped += 1
		return false
	end
	self._queueTail += 1
	self._queue[self._queueTail] = {
		source = source,
		kind = kind,
		anchor = anchor,
		radius = radius,
		flank = flank,
		--[[ Rides the request rather than being looked up at drain time, because
		     by then the wave that asked for it may be over — a boss that failed
		     placement for eight seconds must still arrive as the boss it was
		     requested as, not as whatever the current wave would ask for. ]]
		elite = elite,
	}
	return true
end

function DirectorService:_queuedCount(source: string?): number
	if not source then
		return self._queueTail - self._queueHead + 1
	end
	local total = 0
	for index = self._queueHead, self._queueTail do
		local request = self._queue[index]
		if request and request.source == source then
			total += 1
		end
	end
	return total
end

--[[ Removes every queued request from one source, compacting in place. ]]
function DirectorService:_dropQueued(source: string)
	local write = self._queueHead
	for index = self._queueHead, self._queueTail do
		local request = self._queue[index]
		self._queue[index] = nil
		if request and request.source ~= source then
			self._queue[write] = request
			write += 1
		end
	end
	self._queueTail = write - 1
	if self._queueTail < self._queueHead then
		self._queueHead = 1
		self._queueTail = 0
	end
end

--[[ Drops everything. Used when the Director goes inactive: prep, a scoreboard
     and a lobby all mean the phase that asked for these no longer exists. ]]
function DirectorService:_clearQueue()
	for index = self._queueHead, self._queueTail do
		self._queue[index] = nil
	end
	self._queueHead = 1
	self._queueTail = 0
end

function DirectorService:_dequeue()
	if self._queueHead > self._queueTail then
		return nil
	end
	local request = self._queue[self._queueHead]
	self._queue[self._queueHead] = nil
	self._queueHead += 1
	if self._queueHead > self._queueTail then
		self._queueHead = 1
		self._queueTail = 0
	end
	return request
end

function DirectorService:_placeFor(request, now: number): (Vector3?, string?)
	local characters = self._characters
	if #characters == 0 then
		return nil, "no survivor characters"
	end

	-- Reuse a recently cleared point for the rest of the batch. The point passed
	-- the sight and ground tests moments ago, and a batch that walks in from one
	-- doorway reads as a horde arriving; the same batch scattered around the
	-- room reads as zombies appearing.
	--[[ Keyed on the KIND and the flank as well as the anchor. The search clears
	     a box sized for the body it was run for, and a Boomer is 1.35 Commons
	     wide: a special dequeued in the same tick as a horde batch, or a
	     coordinated partner behind the first special, used to reuse a point
	     cleared for something smaller and fall back to it when the scatter
	     failed, which put big bodies' torsos inside walls. A flank batch
	     reusing the front batch's point split a batch that is meant to be
	     placed once, as a whole. ]]
	local flank = request.flank == true
	local cached = self._placement
	if
		cached
		and request.source ~= SOURCE_BOSS
		and cached.anchor == request.anchor
		and cached.kind == request.kind
		and cached.flank == flank
		and now - cached.at <= SPAWNING.VisibilityGracePeriod
	then
		local bearing = random:NextNumber() * math.pi * 2
		local spread = SPAWN_SPREAD * math.sqrt(random:NextNumber())
		local scattered = cached.position
			+ Vector3.new(math.cos(bearing) * spread, 0, math.sin(bearing) * spread)
		--[[ Re-settled, because the CENTRE was validated and this point was not.
		     See SPAWN_SPREAD. The fallback is the centre itself, which is still
		     legal — two bodies in one silhouette for a second is a cosmetic
		     problem and one inside a wall is not. ]]
		local settled = SpawnPlacement.settle(scattered, request.kind)
		if not settled then
			self._crowded += 1
			self._waveCrowded += 1
		end
		local spot = settled or cached.position
		-- And looked at again: somebody may have turned round to it since (SpawnPlacement.seenNow).
		if not SpawnPlacement.seenNow(characters, spot, request.kind) then
			return spot, nil
		end
		self._placement = nil
	end

	local options
	if request.kind == Enums.Infected.Witch then
		options = WITCH_OPTIONS
		options.unseen = now < self._witchHidesUntil
	elseif request.anchor then
		options = ANCHORED_OPTIONS
		options.anchor = request.anchor
		options.maxDistance = request.radius or PANIC.SpawnRadius
		-- A boss arena is sampled from its centre out, and so is the place a wall
		-- of the wave's comes out of; a panic ring keeps its hole. Set on every
		-- call because the table is shared.
		local outOfThere = request.source == SOURCE_POPULATION
			or (request.source == SOURCE_EVENT and (request.radius or math.huge) <= FROM_THERE)
		options.together = outOfThere
		options.openAir = request.source == SOURCE_POPULATION
			and self._shape ~= nil
			and not self._shape.roofed
		options.ringMin = if request.source == SOURCE_BOSS or outOfThere then 0 else nil
	elseif request.flank then
		options = FLANK_OPTIONS
	else
		options = POPULATION_OPTIONS
	end

	--[[ The clearance test needs to know how big the body is. Set per call on the
	     reused option tables, exactly as anchor and maxDistance already are. ]]
	options.kind = request.kind

	local position, failure = SpawnPlacement.find(characters, options)
	if position then
		self._placement = {
			position = position,
			anchor = request.anchor,
			kind = request.kind,
			flank = flank,
			at = now,
		}
	end
	return position, failure
end

function DirectorService:_drainQueue(now: number)
	--[[ Calm (Studio only; see calmMode). The pacing horde, the wave's
	     population, the specials and every panic event's waves all spawn
	     from this queue, and all of them are dropped here, every tick, before
	     a placement search runs: InfectedService would refuse the bodies
	     anyway, and this way the Director never searches for one that will
	     not be built or reports a horde with nowhere to stand. Bosses stay
	     queued and arrive as ever. Everything above still asks as usual, so
	     turning Calm off picks up from the next request. ]]
	if calmMode() then
		self:_dropQueued(SOURCE_POPULATION)
		self:_dropQueued(SOURCE_PANIC)
		self:_dropQueued(SOURCE_SPECIAL)
		self:_dropQueued(SOURCE_EVENT)
	end
	if now < self._placementBackoffUntil then
		return
	end
	local infected = Registry.find("InfectedService")
	if not infected then
		return
	end

	for _ = 1, MAX_SPAWNS_PER_TICK do
		local request = self:_dequeue()
		if not request then
			break
		end

		--[[ A special that is being tried for again comes only if it might be asked for now: not over what the wave
		     may have, and not into a silence that has begun meanwhile (what an event sends to a place is its own). ]]
		if
			request.since
			and request.source == SOURCE_SPECIAL
			and (
				self:_aliveSpecials() >= self._budget.maxSpecialsAlive
				or (not request.anchor and (self:isHushed() or not self:_specialsAllowed()))
			)
		then
			continue
		end

		--[[ A boss whose kind is at its ceiling waits WITHOUT a search. The
		     spawn below would refuse it anyway, and the request went straight
		     back in the queue, so a Witch that survived wave 8, or a Metallic
		     still alive at the finale, ran a full boss-sized placement search
		     every tick for as long as it lived, and each search held a spawn
		     node on cooldown that the horde could have used. Counting is the
		     cheap half of that, and the only half that can change the answer. ]]
		if request.source == SOURCE_BOSS then
			local definition = InfectedConfig.get(request.kind)
			local ceiling = if definition
				then ModifierConfig.maxAliveFor(Workspace, request.kind, definition.maxAlive)
				else 1
			if infected:getCount(request.kind) >= ceiling then
				self:_enqueue(
					SOURCE_BOSS,
					request.kind,
					request.anchor,
					request.radius,
					request.flank,
					request.elite
				)
				continue
			end
		end

		local position, failure = self:_placeFor(request, now)
		if not position then
			-- Dropped, not retried. The population deficit is recomputed every
			-- interval and will ask again; retrying in place would spend the
			-- whole spawn budget re-running a search that just failed.
			local waits = false
			if request.source ~= SOURCE_POPULATION and request.source ~= SOURCE_BOSS then
				local since = request.since or now
				waits = now - since < TRY_FOR
					and self:_enqueue(
						request.source,
						request.kind,
						request.anchor,
						request.radius,
						request.flank,
						request.elite
					)
				if waits then
					self._queue[self._queueTail].since = since
				end
			end
			if not waits then
				self._starved += 1
				self._starvedReason = failure or "unknown"
			end
			self:_tallyStarve(failure)
			if self._shape and request.source == SOURCE_POPULATION then
				WaveShape.placed(self, self._shape, nil)
			end
			--[[
				A BOSS GOES BACK IN THE QUEUE. Everything else is dropped, and
				that is right: the population deficit is recomputed every
				interval and will simply ask again.

				A boss is asked for ONCE. The old comment here said _updateBosses
				would re-offer it after the retry gap, which is true in campaign
				and false in every wave round ever played — _updateBosses returns
				on its first line while _waveMode is set, and _waveMode latches on
				the first setWaveBudget, which RoundService sends during prep. So
				_bossRetryAt was written and never read again, releaseBoss is
				documented as a thing callers MUST NOT retry, and the wave's Tank
				was gone for good. The team heard the callout and nothing walked
				in; on wave 15 the finale ran with no boss at all.

				It fails precisely when the team is standing in the open with
				clear sight lines — the one case releaseBoss cannot relax — which
				is a situation that resolves itself the moment somebody moves. So
				it is re-queued at the tail, behind whatever else is waiting, and
				the ordinary placement backoff paces the next attempt. _dropQueued
				already leaves SOURCE_BOSS alone across phase changes, so it
				survives to the moment the sight lines change.
			]]
			if request.source == SOURCE_BOSS then
				self._bossRetryAt = now + BOSS_RETRY_INTERVAL
				self:_enqueue(
					SOURCE_BOSS,
					request.kind,
					request.anchor,
					request.radius,
					request.flank,
					request.elite
				)
			end
			self._placementBackoffUntil = now + PLACEMENT_BACKOFF
			break
		end

		local model = infected:spawn(request.kind, position, nil, request.elite)
		-- Counted where the body actually exists, not where one was asked for:
		-- a request InfectedService refuses below is not a spawn.
		if model then
			self._waveSpawned += 1
			if self._shape and request.source == SOURCE_POPULATION then
				WaveShape.placed(self, self._shape, model)
			end
		end
		if not model then
			--[[ Same two cases as releaseBoss, and the same split. _bossRetryAt
			     alone is not a retry: it is only read by _updateBosses, which
			     returns on its first line for the whole of any wave round, so a
			     boss dropped here used to be a boss that never arrived. ]]
			if request.source == SOURCE_BOSS then
				self._bossRetryAt = now + BOSS_RETRY_INTERVAL
				local ceiling = InfectedConfig.get(request.kind)
				local room = if ceiling then ceiling.maxAlive else 1
				--[[ Capped at the kind's own ceiling so a Tank that simply never
				     dies cannot ratchet one stale request per wave into a queue
				     that empties all at once the moment it does. ]]
				if infected:getCount(request.kind) > 0 and self:_queuedCount(SOURCE_BOSS) < room then
					self:_enqueue(
						SOURCE_BOSS,
						request.kind,
						request.anchor,
						request.radius,
						request.flank,
						request.elite
					)
					--[[ And the tick ends here. The request went to the TAIL, and
					     with a spawn budget of two per tick a queue holding little
					     else would dequeue it straight back and spend the second
					     slot re-running a search and a spawn that just failed for
					     a reason nothing since has changed. One attempt per tick;
					     the horde keeps the other slot. ]]
					break
				end
			end
			continue
		end

		if request.source == SOURCE_EVENT or (request.source == SOURCE_PANIC and self._panic.hunts) then
			-- Out of sight and out of earshot, they would stand about where they are.
			local sleepers = Registry.find("SleeperService")
			if sleepers then
				sleepers:hunt(model)
			end
		elseif request.source == SOURCE_SPECIAL then
			self._specialsSpawned += 1
			broadcast(EVENT.Special, { kind = request.kind })
		elseif request.source == SOURCE_BOSS then
			self:_rerollBossFlow(request.kind)
			broadcast(EVENT.Boss, { kind = request.kind, position = position })
			-- As above: a fight moves the pacing state, a hazard does not.
			if InfectedConfig.PeakBosses[request.kind] and not self._shape then
				self:_setState(STATE.SustainPeak)
			end
		end
	end
end

--[[ One reason, tallied. The strings come from SpawnPlacement and name the
     rule that did the rejecting — "18 in sight, 4 too close" — so the tally is
     over whole sentences rather than categories. That is deliberate: the
     sentence is what tells you WHICH rule is starving the map, and bucketing it
     would throw away the only part worth reading. ]]
function DirectorService:_tallyStarve(failure: string?)
	if not DirectorConfig.Spawning.Trace then
		return
	end
	self._waveStarved += 1
	local key = failure or "unknown"
	self._waveReasons[key] = (self._waveReasons[key] or 0) + 1
end

--[[
	What one wave actually did, in one line, at the moment the next one is set.

	Read this when the spawning "feels" wrong. It answers the three questions
	that separate the possible causes from each other and that nothing else in
	this system lines up against a single wave:

	  * spawned vs the wave's own population target — a wave that wanted forty
	    bodies and placed nine is starving, not mis-paced;
	  * starved, with the placement rule that did the rejecting — "in sight"
	    means the team is standing in the open and the Director has nowhere legal
	    to work; "too close" means the map's spawn room is tighter than the
	    distance band; "no floor" or "does not fit" means the map geometry;
	  * crowded, which is not a failure at all — it is the scatter landing
	    somewhere a body does not fit and falling back to the centre, which is a
	    horde arriving in a stack rather than through a doorway.

	Reset after printing, so every line covers exactly one wave.
]]
function DirectorService:_reportWave(finishedIndex: number, wasBreather: boolean)
	if not DirectorConfig.Spawning.Trace then
		return
	end
	if self._waveSpawned == 0 and self._waveStarved == 0 then
		return
	end

	local reasons: { string } = {}
	for reason, count in self._waveReasons do
		table.insert(reasons, string.format("%dx %s", count, reason))
	end
	table.sort(reasons)

	--[[ A breather is its own phase and is labelled as one. It follows a wave
	     and shares its index, so calling it by that index would file the calm's
	     trickle under the wave before it — and a breather that spawns forty
	     bodies is exactly the kind of thing this line is for. ]]
	local phase = if wasBreather
		then string.format("breather after %d", finishedIndex)
		else string.format("wave %d", finishedIndex)

	print(
		string.format(
			"[Director %s] spawned %d · starved %d · crowded %d · target was %d%s",
			phase,
			self._waveSpawned,
			self._waveStarved,
			self._waveCrowded,
			self:_populationTarget(),
			if #reasons > 0 then "  ·  " .. table.concat(reasons, " · ") else ""
		)
	)

	self._waveSpawned = 0
	self._waveStarved = 0
	self._waveCrowded = 0
	table.clear(self._waveReasons)
end

function DirectorService:_reportStarvation(now: number)
	if self._starved == 0 and self._dropped == 0 then
		return
	end
	if now - self._starvedWarnedAt < STARVATION_WARN_INTERVAL then
		return
	end
	self._starvedWarnedAt = now
	warn(
		string.format(
			"[DirectorService] %d spawn(s) had nowhere to go and %d were dropped from a full queue "
				.. "in the last %ds — last reason: %s",
			self._starved,
			self._dropped,
			STARVATION_WARN_INTERVAL,
			self._starvedReason
		)
	)
	self._starved = 0
	self._dropped = 0
end

--[[ Reported separately from starvation, and much more quietly, because it is
     not a failure: every one of these still spawned. It is the map telling you
     its cleared spawn points are one body wide. ]]
function DirectorService:_reportCrowding(now: number)
	if self._crowded == 0 then
		return
	end
	if now - self._crowdedWarnedAt < CROWDING_WARN_INTERVAL then
		return
	end
	self._crowdedWarnedAt = now
	print(
		string.format(
			"[DirectorService] %d spawn(s) in the last %ds had no room to spread and stacked on "
				.. "the batch point instead — the cleared placements near the team are about one "
				.. "body wide. More FL_SpawnNode parts in open ground would spread the horde out",
			self._crowded,
			CROWDING_WARN_INTERVAL
		)
	)
	self._crowded = 0
end

-- ════════════════════════════════════════════════════════════════════════════
--  Difficulty
-- ════════════════════════════════════════════════════════════════════════════

--[[ How hard the round is, by its HardnessConfig id. RoundService says it as a round starts, with what the vote came to
     (Round/DifficultyVoteService), and nobody says anything else until the next one.

     The attribute is where it is kept, and there is no second copy: whatever asks, the Director, the damage, a
     special's health or a screen, asks HardnessConfig.current(), and that reads this. ]]
function DirectorService:setDifficulty(name: string): boolean
	if not HardnessConfig.get(name) then
		warn(string.format("[DirectorService] setDifficulty(%q): no such difficulty", tostring(name)))
		return false
	end
	setGameAttribute(Attributes.Game.Difficulty, name)
	return true
end

function DirectorService:getDifficulty(): string
	return HardnessConfig.current().id
end

function DirectorService:getDifficultyProfile(): HardnessConfig.Hardness
	return HardnessConfig.current()
end

-- ════════════════════════════════════════════════════════════════════════════
--  Replication
-- ════════════════════════════════════════════════════════════════════════════

function DirectorService:_publish()
	setGameAttribute(Attributes.Game.PacingState, self._state)
	setGameAttribute(Attributes.Game.AliveSurvivors, #self._survivors)

	--[[ Written every tick, so the HUD vignette and the music mix have a live
	     number to lerp against rather than a value that only moves on a state
	     change. Rounded to two decimals first — nothing reading this can tell
	     0.6231 from 0.6234 — and pushed through setGameAttribute, so a value
	     that has not actually moved costs no replication at all. ]]
	setGameAttribute(Attributes.Game.TeamIntensity, math.floor(self._teamIntensity * 100 + 0.5) / 100)

	-- InfectedService keeps this current on every spawn and death; this only
	-- catches a count that drifted, and costs nothing when it has not.
	local infected = Registry.find("InfectedService")
	if infected then
		setGameAttribute(Attributes.Game.InfectedAlive, infected:getCount())
	end
end

Registry.register("DirectorService", DirectorService)

return DirectorService
