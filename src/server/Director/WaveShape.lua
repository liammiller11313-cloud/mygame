--!nonstrict
--[[
	WaveShape: quiet, a warning, a wall, clearing up, calm.

	A wave used to be a drip that never ended. It opened at the first second and closed at the horn, so nobody ever
	saw the street empty, and the only big crowds came because somebody was already hurt. This file spends the same
	bodies another way, in Classic and Campaign (RoundService asks for it as a wave begins; Versus and EVERY MAN FOR
	THEMSELVES never do, and keep the Director's own pacing):

	  Stalk   BuildUp       a nearly empty street, with one or two walkers in it
	  Warn    BuildUp       the howl, from the side the wall will come from, and a few seconds to turn round
	  Surge   SustainPeak   the wall: everything from that one side, as fast as bodies can be built
	  Clear   PeakFade      nobody new until it is dealt with
	  Lull    Relax         nobody at all, until the next wall's Stalk or the breather

	The states are the Director's four, so whatever reads them needs to know nothing about this. What is told
	besides is the DirectorEvent SurgeWarning, for the music, and DirectorService.surgeWarned, for the server.

	── HOW MANY ────────────────────────────────────────────────────────────────
	What the drip sent in a wave like this one was measured over whole rounds, and `bodiesFor` is that
	(DirectorConfig.WaveShape). The walkers come out of it and the walls share the rest. Since the guns take two
	rounds to a head it is three quarters of that for a team, and less than half for somebody alone, whose kills
	pay double for it (EconomyConfig.AloneWorth). A team in trouble gets a smaller wall by the same pressure that
	thinned the drip, waits up to HoldMost longer for it, and is never sent what it had no time left to meet.
	Somebody alone gets theirs a few at a time.

	── WHAT CAN CUT IN ─────────────────────────────────────────────────────────
	A panic (an alarm, a surge event) is a wall of its own: the shape stands back until it is over and goes on from
	Clear. A hush (DirectorService:hush, a tower that was just lit) ends whatever was coming; what had not been sent
	yet goes into the next wall. And no wall is begun on top of a boss who has to be stood against, for the first
	BossFirst seconds: the fight is with him.

	One shape a wave, made by `begin` and held by DirectorService, which calls `step` and `send` on its own tick and
	drops it as the wave ends. Every time in it is the Director's own clock, so a pause stops it too.
]]

local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)

local SpawnPlacement = require(script.Parent.SpawnPlacement)
local SpawnVolume = require(script.Parent.SpawnVolume)

local SHAPE = DirectorConfig.WaveShape
local ALONE = GameModeConfig.Alone
local SPAWNING = DirectorConfig.Spawning
local STATE = Enums.PacingState
local COMMON = Enums.Infected.Common
local COMMON_CEILING = InfectedConfig.get(COMMON).maxAlive

-- DirectorService's own name for the wave's bodies in its queue (SOURCE_POPULATION).
local POPULATION = "population"

-- The howl's row in AudioConfig.Infected, which carries its caption.
local HOWL = "HordeHowl"

local WaveShape = {}

local random = Random.new()

-- The false alarms of this round, so that a howl goes on meaning something.
local fakes = { count = 0, lastWave = 0 }

export type Shape = {
	wave: number,
	step: string, -- "Stalk" | "Warn" | "Surge" | "Clear" | "Lull"
	at: number, -- when this step began
	ends: number, -- when the wave does
	seconds: number, -- how long all of it is
	row: any, -- the wave's own `shape`, or an empty table
	surgeMost: number, -- the longest a wall goes on coming
	clearMost: number, -- and the longest it is waited for
	finale: boolean,
	walls: number, -- still to come
	planned: number,
	sent: number, -- bodies of this wave that stand on the map or did
	stalk: number, -- how long this Stalk lasts
	walkers: number, -- how many may be about in it
	ease: number, -- how much of a wall it is to be, 1 unless they could not be waited for any longer
	due: number, -- what is left of the wall that is coming now
	most: number, -- the most that were up at once in it
	spot: Vector3?, -- where it comes from
	side: Vector3?, -- and which way that is from the team, flat, as the howl said it
	roofed: boolean, -- there was no place for it but under a roof
	missed: number, -- bodies in a row that found no room there
	fake: boolean, -- this howl is followed by nothing
	lied: boolean, -- and there has been one like that
	called: boolean, -- somebody made a noise: the wall comes now
	lie: boolean, -- and it is to be a false alarm (TestSwitches)
	alone: boolean, -- it is for one player with nobody beside them
	oneSide: boolean, -- and one of the first: all of it comes from one side (GameModeConfig.Alone)
	behind: boolean, -- the wall that is coming now was sent round the back
}

-- ── how many ────────────────────────────────────────────────────────────────

--[[
	What this wave is worth in bodies, from here to its end, as things stand now.

	The wave's own two scales and whatever the round's modifier or Campaign's dark adds to them are in the budget
	already, multiplied by the headcount's. The headcount is taken out again and put back as `Team`: the drip was
	held up by how fast a team could kill, so half the players never met a third of the bodies, whatever the scales said.
]]
local function bodiesFor(director: any, shape: Shape): number
	local budget = director:getWaveBudget()
	local crew = GameModeConfig.headcountRow(budget.headcount or 4)
	local scale = budget.populationScale / math.max(crew.population, 1e-3)
	local rate = budget.spawnRateScale / math.max(crew.spawnRate, 1e-3)
	local team = SHAPE.Team[math.clamp(budget.headcount or 4, 1, #SHAPE.Team)]
	local seconds = math.min(shape.seconds, SHAPE.LongFrom)
		+ math.max(shape.seconds - SHAPE.LongFrom, 0) * SHAPE.LongWorth
	return SHAPE.BodiesPerSecond
		* math.max(scale * rate, 0) ^ SHAPE.Steep
		* team
		* seconds
		* (shape.row.bodies or 1)
		* director:getDifficultyProfile().populationScale
		* director:getLean()
end

-- Commons that are up and awake. A nest that is asleep is nobody's wall.
local function awake(infected: any): number
	return math.max(infected:getCount(COMMON) - infected:getDormantCount(), 0)
end

-- Whether what is still up is enough to keep the team busy: no moment for another wall.
local function isBusy(director: any, up: number): boolean
	return up > math.max(director:_populationTarget() * SHAPE.BusyAt, SHAPE.WallLeast)
end

--[[ A boss who has to be stood against is up, this wave's or one left over from the wave before, and the street has
     not been quiet for so long that the wave would run out on him. A team in Campaign's finale is not let off. ]]
local function isWithBoss(director: any, infected: any, shape: Shape, gone: number): boolean
	if gone >= SHAPE.BossFirst or (shape.finale and not director:isAlone()) then
		return false
	end
	for kind in InfectedConfig.PeakBosses do
		if infected:getCount(kind) > 0 then
			return true
		end
	end
	return false
end

-- ── where from ──────────────────────────────────────────────────────────────

-- A street and not a room: a few of the ways out of it are free. A crowd is lost whole where one body would only be stuck.
local function isOpen(spot: Vector3): boolean
	local from = spot + Vector3.yAxis * SPAWNING.SpawnGroundClearance
	local ignore = { Workspace:FindFirstChild("Infected") }
	local free = 0
	for turn = 0, 7 do
		local angle = turn * math.pi / 4
		local to = from + Vector3.new(math.cos(angle), 0, math.sin(angle)) * SHAPE.OpenFar
		if RaycastUtil.hasLineOfSight(from, to, ignore, "Infected") then
			free += 1
		end
	end
	return free >= SHAPE.OpenWays
end

--[[
	The one place this wall comes out of, and it is chosen as the howl goes up, so that the howl can come from there.

	A few places are looked at and the best is taken: for a wall from behind, the one furthest from where the team is
	looking, and for one that has howled already, the one most on that side. In the open air, unless the team is indoors
	itself or there is no open air to be had. Nil when there is no legal place at all just now; the wall then comes as
	the drip did, from wherever each body finds room.
]]
local function chooseSpot(director: any, shape: Shape, behind: boolean): Vector3?
	local characters = director._characters
	local facing = Vector3.zero
	local centre, count = Vector3.zero, 0
	for _, character in characters do
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			facing += root.CFrame.LookVector * Vector3.new(1, 0, 1)
			centre += root.Position
			count += 1
		end
	end
	if count == 0 then
		return nil
	end
	centre /= count

	local options = {
		minDistance = SPAWNING.MinDistanceFromSurvivor,
		maxDistance = SHAPE.WallFurthest,
		requireOutOfSight = SPAWNING.RequireOutOfSight,
		minFlowAhead = if behind then -SPAWNING.MaxFlowAhead else SPAWNING.MinFlowAhead,
		maxFlowAhead = if behind then -SPAWNING.MinDistanceFromSurvivor * 0.5 else SPAWNING.MaxFlowAhead,
		attempts = SPAWNING.MaxSpawnAttempts,
		kind = COMMON,
		openAir = not shape.roofed,
	}
	-- Away from this is better: from where they look, or from where it did not howl.
	local against = if shape.side then -shape.side else facing
	local best, bestScore = nil, math.huge
	local wanted, had = if behind or shape.side then 3 else 1, 0
	for _ = 1, SHAPE.Places do
		if had >= wanted then
			break
		end
		local spot = SpawnPlacement.find(characters, options)
		if not spot and options.openAir then
			options.openAir = false
			spot = SpawnPlacement.find(characters, options)
			shape.roofed = spot ~= nil
		end
		if spot then
			local way = (spot - centre) * Vector3.new(1, 0, 1)
			local score = if way.Magnitude > 1 and against.Magnitude > 0.1
				then way.Unit:Dot(against.Unit)
				else 0
			if isOpen(spot) then
				had += 1
			else
				score += 10 -- better than nothing
			end
			if score < bestScore then
				best, bestScore = spot, score
			end
		end
	end
	return best
end

-- Whether a place is on the side the howl came from. Every place is, where nobody knows of a side.
local function isOnSide(director: any, shape: Shape, at: Vector3): boolean
	local centre = director:getTeamCentre()
	return shape.side == nil or centre == nil or (at - centre):Dot(shape.side) > 0
end

--[[ Another place for the wall that is out already. chooseSpot takes the one most on that side, and that can still be
     another street; for somebody alone in the first waves there is then none, and the wall stays where it is. ]]
local function otherSpot(director: any, shape: Shape): Vector3?
	local other = chooseSpot(director, shape, false)
	return if other and shape.oneSide and not isOnSide(director, shape, other) then nil else other
end

--[[
	Whether anybody can walk from there, asked while the howl is still in the air: a wall that comes out of one place is
	lost whole when that place is a yard with no gate, where the drip lost one body. A place with no way to the team is
	changed for another on the same side, a few times; and when none of them has one, it is the way that cannot be
	found (somebody on a roof), and the last of them will do.

	ComputeAsync yields, so it has a thread of its own, and an answer for a warning that is over is thrown away.
]]
local function askTheWay(director: any, shape: Shape, tries: number)
	local spot, asked = shape.spot, shape.at
	local target = director:getNearest(spot)
	if not spot or not target then
		return
	end
	task.spawn(function()
		-- As a Common's own brain asks for one.
		local body = SpawnVolume.sizeFor(COMMON)
		local path = PathfindingService:CreatePath({
			AgentRadius = body.X * 0.5,
			AgentHeight = body.Y,
			AgentCanJump = true,
			-- Boards across the way are a longer way and no wall (Level/BoardService).
			Costs = { FL_Boards = ClassicConfig.Boards.Cost },
		})
		local ok = pcall(function()
			path:ComputeAsync(spot + Vector3.yAxis * 2, target)
		end)
		if not ok or shape.step ~= "Warn" or shape.at ~= asked or shape.spot ~= spot then
			return
		end
		if path.Status ~= Enum.PathStatus.Success and tries < SHAPE.WayTries then
			local other = otherSpot(director, shape)
			if other then
				shape.spot = other
				askTheWay(director, shape, tries + 1)
			end
		end
	end)
end

--[[ The howl, and the words for whoever plays without sound. It comes from where the wall will, or, with no such
     place, from nowhere in particular over the team. ]]
local function howl(director: any, shape: Shape)
	local centre = director:getTeamCentre()
	local at = shape.spot or centre
	if not at then
		return
	end
	local way = if centre then (at - centre) * Vector3.new(1, 0, 1) else Vector3.zero
	-- No further off than it carries, so that the last wave and the first are heard alike.
	if centre and way.Magnitude > SHAPE.HowlFrom then
		at = centre + way.Unit * SHAPE.HowlFrom
	end

	local audio = Registry.find("AudioService")
	local cue = AudioConfig.Infected[HOWL]
	if audio and audio:playAt(cue, at) then
		Remotes.fireInRange(
			"InfectedCue",
			at,
			cue.rollOffMax * AudioConfig.CaptionReach,
			{ key = HOWL, position = at }
		)
	end

	shape.side = if way.Magnitude > 1 then way.Unit else nil
	director:warnOfSurge(at, shape.side, SHAPE.Warn, shape.fake)
end

-- ── one wave ────────────────────────────────────────────────────────────────

-- A new round has had no false alarms yet.
function WaveShape.forget()
	fakes.count, fakes.lastWave = 0, 0
end

--[[ The shape of the wave that begins now. `row` is its own `shape` in GameModeConfig.Waves, if it has one, and
     `called` says that a noise in the breather has already brought the first wall, `headcount` how many play, and
     `longer` how many times as long as Classic's the wave is. ]]
function WaveShape.begin(
	wave: number,
	now: number,
	seconds: number,
	row: any?,
	finale: boolean,
	called: boolean,
	headcount: number,
	longer: number
): Shape
	local own = row or {}
	local last = SHAPE.Finale
	if finale and not row then
		own = { stalk = last.Stalk, clear = last.ClearMost, lull = last.Lull, again = last.Again }
	end
	local big = if headcount >= SHAPE.Big.From then SHAPE.Big else SHAPE
	local every = if finale then last.SurgeEvery else big.SurgeEvery * longer
	local walls = own.walls or math.max(1, math.floor(seconds / every))
	local quiet = if own.stalk
		then own.stalk
		else random:NextNumber(SHAPE.StalkMin, if walls > 1 then SHAPE.StalkMid else SHAPE.StalkMax)
	local alone = headcount == 1
	local oneSide = alone and wave <= ALONE.Early and not finale
	if alone and not finale and not own.stalk then
		quiet += ALONE.Quiet
	end
	return {
		wave = wave,
		step = "Stalk",
		at = now,
		ends = now + seconds,
		seconds = seconds,
		row = own,
		surgeMost = own.surge or big.SurgeMost,
		clearMost = own.clear or big.ClearMost,
		finale = finale,
		walls = walls,
		planned = walls,
		sent = 0,
		stalk = if called then 0 else quiet,
		walkers = if own.stalk or oneSide then 0 else SHAPE.Walkers,
		ease = 1,
		due = 0,
		most = 0,
		spot = nil,
		side = nil,
		roofed = false,
		missed = 0,
		fake = false,
		lied = false,
		called = called,
		lie = false,
		alone = alone,
		oneSide = oneSide,
		behind = false,
	}
end

--[[ Whether this howl is the one that nothing follows. Rare, from wave 6, never in two waves running, and only where
     the wave has time for the real one after it. ]]
local function isFake(shape: Shape, now: number): boolean
	local fake = SHAPE.Fake
	if
		shape.called
		or shape.finale
		or shape.wave < fake.FromWave
		or fake.NotIn[shape.wave]
		or next(shape.row) ~= nil
		or shape.lied
		or shape.walls < shape.planned
		or fakes.count >= fake.Most
		or shape.wave - fakes.lastWave <= 1
		or shape.ends - now < fake.NeedsLeft
	then
		return false
	end
	return random:NextNumber() < fake.Chance
end

local function go(shape: Shape, step: string, now: number)
	shape.step, shape.at = step, now
end

local function sound(director: any, shape: Shape, now: number)
	local behind = shape.row.from == "behind"
	if not behind then
		local temperament = Registry.find("DirectorTemperament")
		behind = temperament ~= nil and temperament:shouldFlank()
		-- Nobody is there to have seen it: from in front in the first waves, and half as often from behind after them.
		if behind and shape.alone and (shape.oneSide or random:NextNumber() >= ALONE.Behind) then
			behind = false
		end
	end
	shape.behind = behind
	shape.side = nil
	shape.spot = chooseSpot(director, shape, behind)
	shape.missed = 0
	go(shape, "Warn", now)
	howl(director, shape)
	if shape.spot and not shape.fake then
		askTheWay(director, shape, 1)
	end
end

-- The wall sets out: what is left of the wave, shared by the walls that are left.
local function surge(director: any, shape: Shape, now: number)
	local left = bodiesFor(director, shape) - shape.sent
	shape.due = math.max(math.floor(left / math.max(shape.walls, 1) * shape.ease + 0.5), SHAPE.WallLeast)
	shape.walls -= 1
	shape.most = 0
	shape.called = false
	go(shape, "Surge", now)
	director:_setState(STATE.SustainPeak)
	--[[ And whoever is still about comes along: what lost sight of the team in the last fight would stand where it was
	     for the rest of the round, and take a place in this wall. ]]
	local infected, sleepers = Registry.find("InfectedService"), Registry.find("SleeperService")
	if infected and sleepers then
		for _, model in infected:getAlive(COMMON) do
			if
				not infected:isDormant(model)
				and (not shape.oneSide or isOnSide(director, shape, model:GetPivot().Position))
			then
				sleepers:hunt(model)
			end
		end
	end
end

-- Nobody new. What was still to be sent stays in the wave's count, and so goes to the next wall.
local function clear(director: any, shape: Shape, now: number)
	shape.due = 0
	go(shape, "Clear", now)
	director:_setState(STATE.PeakFade)
end

function WaveShape.step(director: any, shape: Shape, now: number)
	local infected = Registry.find("InfectedService")
	if not infected then
		return
	end
	local up = awake(infected)

	--[[ Somebody else's wall. From its warning on this one stands back, and it counts as cleared from when the last of
	     it was sent. ]]
	if director:isPanicking() then
		if shape.step ~= "Clear" then
			shape.due = 0
		end
		go(shape, "Clear", now)
		return
	end
	-- Or a silence somebody asked for. The time in it is nobody's: a Lull begins when it is over.
	if director:isHushed() then
		if shape.step == "Surge" then
			shape.walls += 1
			clear(director, shape, now)
		elseif shape.step ~= "Clear" then
			go(shape, "Lull", now)
			director:_setState(STATE.Relax)
		end
	end

	local gone = now - shape.at
	local left = shape.ends - now
	if shape.step == "Stalk" then
		director:_setState(STATE.BuildUp)
		local whole = not isBusy(director, up) and not director:isTeamStruggling()
		local hold = if shape.finale
			then SHAPE.Finale.Hold
			elseif shape.lied then SHAPE.Fake.HoldMost
			else SHAPE.HoldMost
		if not shape.called and isWithBoss(director, infected, shape, gone) then
			return
		end
		-- A boss had nearly all of the wave: no howl for a wall that would only land in the break.
		if
			not shape.called
			and not shape.finale
			and left <= SHAPE.NeedsLeft
			and gone > shape.stalk + SHAPE.HoldMost + 1
		then
			return
		end
		if shape.called or (gone >= shape.stalk and (whole or gone >= shape.stalk + hold)) then
			shape.ease = if whole or shape.finale then 1 else SHAPE.Eased
			-- Not for a team that had to be waited for: they have had their silence.
			shape.fake = shape.lie or (whole and gone < shape.stalk + 1 and isFake(shape, now))
			sound(director, shape, now)
		end
	elseif shape.step == "Warn" then
		if gone < SHAPE.Warn then
			return
		end
		if shape.fake then
			-- Nothing. And then, when somebody has said that it was nothing, the wall after all.
			fakes.count += 1
			fakes.lastWave = shape.wave
			shape.fake, shape.lie, shape.called = false, false, false
			shape.lied = true
			shape.walls = 1
			shape.stalk = random:NextNumber(SHAPE.Fake.NothingMin, SHAPE.Fake.NothingMax)
			shape.walkers = 0
			go(shape, "Stalk", now)
			return
		end
		surge(director, shape, now)
	elseif shape.step == "Surge" then
		shape.most = math.max(shape.most, up)
		local allOut = shape.due <= 0 and director:_queuedCount(POPULATION) == 0
		-- The drums stay until it is half dealt with. A team that cannot do it is not sent the rest for ever.
		if (allOut and up <= shape.most * 0.5) or gone >= shape.surgeMost then
			clear(director, shape, now)
		end
	elseif shape.step == "Clear" then
		director:_setState(STATE.PeakFade)
		if
			up <= SHAPE.ClearedAt
			or gone >= shape.clearMost
			or (shape.called and not isBusy(director, up))
		then
			go(shape, "Lull", now)
			director:_setState(STATE.Relax)
		end
	elseif shape.step == "Lull" then
		if shape.called and shape.walls > 0 then
			go(shape, "Stalk", now)
		elseif shape.walls > 0 and gone >= (shape.row.lull or SHAPE.LullMin) and left > SHAPE.NeedsLeft then
			shape.stalk = if shape.row.lull
				then shape.row.again or 0
				else random:NextNumber(SHAPE.AgainMin, SHAPE.AgainMax)
			shape.walkers = SHAPE.Walkers
			go(shape, "Stalk", now)
		end
	end
end

--[[ What is sent on this tick, if anything is. DirectorService asks when its own hush allows it. ]]
function WaveShape.send(director: any, shape: Shape, now: number)
	local infected = Registry.find("InfectedService")
	if not infected or (shape.step ~= "Stalk" and shape.step ~= "Surge") then
		return
	end
	local queued = director:_queuedCount(POPULATION)
	local up = awake(infected)

	if shape.step == "Stalk" then
		-- One at a time, and not in the last seconds: whoever is seen then belongs to the wall.
		if up + queued < shape.walkers and now - shape.at < shape.stalk - 2 then
			director:_enqueue(POPULATION, COMMON)
			director._nextPopulationAt = now + SHAPE.WalkerEvery
		end
		return
	end

	--[[ No more at once than the wave allows, with a little on top: this is the moment the rest of the wave was
	     kept quiet for. ]]
	local headcount = math.clamp(director:getWaveBudget().headcount or 4, 1, #SHAPE.MostUp)
	-- As many as that headcount can turn round for, by how hard the round is (HardnessConfig).
	local hard = HardnessConfig.current().populationScale
	local mostUp = if shape.behind and shape.alone then ALONE.MostBehind else SHAPE.MostUp[headcount]
	local room = math.min(
		math.ceil(director:_populationTarget() * (shape.row.room or SHAPE.Room)),
		math.floor(mostUp * hard + 0.5),
		COMMON_CEILING
	) - up - queued
	local alone = headcount == 1
	local batch = if alone then SHAPE.BatchAlone else SHAPE.Batch
	-- With no place for this wall the first one says where it is, and the others come after him (placed).
	if shape.oneSide and not shape.spot then
		batch = 1 - queued
	end
	for _ = 1, math.min(batch, shape.due - queued, room) do
		if not director:_enqueue(POPULATION, COMMON, shape.spot, SHAPE.WallWide) then
			break
		end
	end
	director._nextPopulationAt = now + (if alone then SHAPE.BatchEveryAlone else SHAPE.BatchEvery)
end

--[[ A body of the shape's stands on the map (or, `model` nil, found no room there). A wall is told where to go: put
     down out of sight and out of earshot, it would stand about until somebody walked into it. ]]
function WaveShape.placed(director: any, shape: Shape, model: Model?)
	if not model then
		shape.missed += 1
		if shape.missed >= SHAPE.MissedMost and shape.spot then
			-- They have walked round to where they can see it. Another one on that side, if there is one.
			shape.missed = 0
			shape.spot = otherSpot(director, shape) or (if shape.oneSide then shape.spot else nil)
		end
		return
	end
	shape.missed = 0
	shape.sent += 1
	if shape.step == "Surge" then
		shape.due -= 1
		if shape.oneSide and not shape.spot then
			local at = model:GetPivot().Position
			local centre = director:getTeamCentre()
			local way = if centre then (at - centre) * Vector3.new(1, 0, 1) else Vector3.zero
			shape.spot = at
			shape.side = if way.Magnitude > 1 then way.Unit else nil
		end
		local sleepers = Registry.find("SleeperService")
		if sleepers then
			sleepers:hunt(model)
		end
	end
end

return WaveShape
