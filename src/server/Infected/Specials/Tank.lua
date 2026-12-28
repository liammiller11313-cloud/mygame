--!strict
--[[
	Tank — the set piece.

	Four thousand health, immune to a shove, and faster than a survivor who stops
	to shoot. That last clause is the whole design: the Tank cannot be outrun by
	anybody who wants to damage it, so the team has to move as a unit and fire in
	turns. It is the most cooperative the game ever gets, and every number here
	protects that shape rather than trying to be difficult on its own.

	Three times in its life it staggers from what it has taken. When, is for
	HitFeelConfig.Stumble and InfectedService; here it only begins nothing meanwhile.

	Two attacks:
	  * The swing. attack.damage in a wide arc that throws survivors clear, which
	    is what stops the team clumping in a doorway and taking it down as a
	    firing squad.
	  * The rock. It tears a chunk out of the world and arcs it at whoever is
	    furthest away, so distance is not a solution either. Damage lands through
	    DamageService:applyExplosion, so cover genuinely works against it.

	And one window, which is the only thing here a team can EARN. A swing that
	lands on nobody overextends it: rooted where it stands and taking double for a
	second and a half. See THE WINDOW below — it is the answer to a Tank that was
	otherwise beaten purely by spending ammunition.

	Fire is the intended counter — burnDamagePerSecond is 80, three times a
	Common's — and that lives in InfectedService's ignite path, not here.

	The music reacts to Attributes.Game.TankActive, which InfectedService owns and
	writes off its own live counts. This file used to set and clear it too, with a
	scan for "is another one still standing" — and that was a second writer racing
	one that already knew the answer.

	Getting stuck is the failure mode that would ruin the encounter, so there is
	an explicit answer: if the Tank makes no progress toward its target for a few
	seconds, it stops pathing and smashes straight at it.

	── WHY NO TWO OF THEM ARE THE SAME ─────────────────────────────────────────
	Everything above describes one Tank. A team that has fought six of them has
	fought the same one six times, and once a set piece is memorised it stops
	being a set piece. Three things vary per body, and none of them change how
	hard it is — only what it does first and when.

	  * THE OPENING. Rolled on spawn, and it owns roughly the first ten seconds.
	    It either walks in roaring, opens at range with a rock before anyone has
	    seen it, or arrives quietly at walking pace and does not announce itself
	    until it is already close. See OPENINGS.
	  * THE TEMPO. A per-body multiplier on every cooldown. Its real job is the
	    pack: two Tanks released three seconds apart on the same tempo swing in
	    unison, which reads as one enormous attack rather than two, and a team
	    that dodges one dodges both.
	  * THE ENRAGE. Below a quarter health it gets faster and acts oftener. This
	    is deliberately the same quarter at which the boss bar goes hot, so the
	    readout a team is already watching is the warning rather than a second
	    thing to learn.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Types = require(Shared.Types)

local TankRockModel = require(script.Parent.Parent.Parent.Assets.TankRockModel)
local Support = require(script.Parent.Support)

local DEFINITION = InfectedConfig.Definitions[Enums.Infected.Tank]
local ATTACK = DEFINITION.attack

local PHASE = table.freeze({
	Pursue = "Pursue", -- the brain drives
	Swing = "Swing", -- rooted, arms up, arc about to land
	Tear = "Tear", -- rooted, ripping a chunk out of the floor
	Exposed = "Exposed", -- swung at nothing; rooted, wide open, taking double
	Direct = "Direct", -- pathing gave up; walking straight at the target
})

-- Half-angle of the melee arc. Wide enough that standing shoulder to shoulder
-- gets the whole team hit, which is the entire reason to spread out.
local SWING_HALF_ANGLE = 70
-- Reach is attack.range plus a little slack, so a survivor backpedalling at the
-- instant of impact still eats it. Anything tighter makes the swing feel like it
-- passed through them.
local SWING_REACH = ATTACK.range * 1.15
local SWING_RECOVER = 0.35

--[[
	THE WINDOW.

	Metallic's own header makes the argument this exists to answer: "a boss with
	no window is a boss you shoot continuously, which is the same as a boss with
	more health; a boss with a window is a boss you bait." The Tank had no window
	at all. Four thousand health, stagger immunity, and three things that vary per
	body — none of which a team can PUNISH. Every Tank fight was the same
	transaction: spend ammunition, take the hits you were always going to take.

	So a swing that lands on nobody overextends it. Rooted where it stands, taking
	double, for a second and a half. It is the mirror of the Metallic's overheat
	and deliberately not a copy of it: the Metallic's window is granted at the end
	of a charge whether the charge worked or not, and this one has to be EARNED by
	getting out of a 70-degree arc during a 0.4-second wind-up. The behaviour the
	Tank was already built to demand — spread out, move, do not stand in front of
	it — is now the behaviour that kills it faster.

	── WHY IT HAS A COOLDOWN ───────────────────────────────────────────────────
	Without one this is not a punish, it is a farm. A Tank swings on a 1.4-second
	cooldown and a team that walks backwards in a circle makes it whiff every one
	of them, which would leave it permanently at double damage and turn the
	hardest fight in the round into the easiest. Eight seconds is roughly one
	window per rock, so a dodge is worth something and kiting is not a strategy.

	── AND WHY THE ENRAGE TAKES MOST OF IT ─────────────────────────────────────
	Same fraction the Metallic loses, for the same reason: the last quarter of the
	bar is where the fight is supposed to get worse, and a window that stayed full
	length would mean the enrage made a Tank easier to kill than it was at half
	health.
]]
local EXPOSED_TIME = 1.5
local EXPOSED_MULTIPLIER = 2.0
local EXPOSED_COOLDOWN = 8
local EXPOSED_ENRAGE = 0.6 -- fraction of the window that survives the enrage

-- Being thrown is the point of the swing: it breaks up the firing line and costs
-- the survivor the time it takes to get up and re-aim.
local LAUNCH_SPEED = 62
local LAUNCH_LIFT = 34
-- The server has to own the victim's physics for the throw to land at all; kept
-- short because a character that stays server-simulated feels laggy to play.
local LAUNCH_OWNERSHIP_TIME = 0.8

-- The rock. Interval is jittered so a team cannot count seconds between throws.
local ROCK_INTERVAL_MIN = 9
local ROCK_INTERVAL_MAX = 15
local ROCK_MIN_RANGE = 26 -- inside this it just swings
local ROCK_MAX_RANGE = 220
local ROCK_TEAR_TIME = 1.1 -- visible, audible, and long enough to break sightline
--[[ How big the rock reads across. stepTear holds it 0.9 of this above the
     Tank's root, and the chunk of road built round the smaller cube at its
     heart (ROCK_CORE, Assets/TankRockModel) comes out about this size. ]]
local ROCK_SIZE = 5.5
--[[ The cube at the heart of the rock, unseen, and the only part of it the code
     moves, throws, raycasts and detonates. It is smaller than ROCK_SIZE because
     of what is welded round it: at 4.33 the finished chunk shows about as much
     as a 5.5 cube does from an average angle (0.92 of it, its silhouette
     averaged over 300 view directions with the rebar). The chunk is scaled
     with it, so a bigger core is a bigger rock. It must stay the biggest part in
     the rock, which keeps it the assembly's root. Neither the blast nor the ray
     test depends on it. ]]
local ROCK_CORE = 4.33
local ROCK_SPEED = 130 -- studs per second of flight time budget, not muzzle speed
local ROCK_MIN_FLIGHT = 0.45
local ROCK_MAX_FLIGHT = 2.4
local ROCK_LIFETIME = 6
local ROCK_BLAST_RADIUS = 14
--[[ How long one puff of the rock's dust lives, and how long a burst rock
     waits, hidden, before it goes: a little longer than the longest puff, so
     the plume along its arc and the cloud it bursts into fade out on their own
     instead of vanishing with it (see retireRock). ]]
local ROCK_DUST_LIFETIME = NumberRange.new(0.9, 1.6)
local ROCK_SETTLE_TIME = ROCK_DUST_LIFETIME.Max + 0.1
local ROCK_DUST_IMPACT = 24 -- puffs in the cloud it bursts into
-- How far ahead of a moving survivor the throw aims. Not a full lead: a Tank that
-- never misses a running target is a Tank you cannot dodge.
local ROCK_LEAD = 0.55

-- Stuck detection. Sampled on a slow clock; three bad samples in a row and it
-- stops trusting the path.
local STUCK_SAMPLE = 1.0
local STUCK_PROGRESS = 1.5 -- studs of closing per sample that counts as progress
local STUCK_SAMPLES_TO_GIVE_UP = 3
local DIRECT_TIME = 3.0 -- how long it smashes straight ahead before pathing again
local DIRECT_PROBE = 4.0

local FOOTSTEP_INTERVAL = 0.42
local ROAR_INTERVAL = 11
local SCAN_INTERVAL = 0.3

--[[ How this body opens. Rolled once on spawn and spent within about ten
     seconds; after that every Tank behaves the same, which is the point — the
     variation is in the arrival, not in the fight. ]]
local OPENING = table.freeze({
	-- Straight in, roaring, no rock until the first interval is up. The
	-- classic, and the one wave 5 wants a team to meet first.
	Charge = "Charge",
	-- Opens with the rock. A team hears the roar and then takes a hit from
	-- somewhere they have not looked yet.
	Artillery = "Artillery",
	-- Walks in at survivor pace and says nothing. The scariest of the three by
	-- some distance, because the audio cue a team relies on to locate a Tank is
	-- simply not there until it is already inside the room.
	Stalk = "Stalk",
})
local OPENINGS = table.freeze({ OPENING.Charge, OPENING.Artillery, OPENING.Stalk })

local STALK_TIME = 6.5 -- how long the quiet lasts before it announces itself
local STALK_SPEED = 0.62 -- fraction of run speed while stalking

--[[ Per-body cooldown multiplier. Deliberately not centred on 1: a Tank that is
     slightly slower than the book is still a Tank, and the pack only needs the
     two bodies to disagree with each other. ]]
local TEMPO_MIN = 0.85
local TEMPO_MAX = 1.18

--[[ The enrage. The fraction is shared with BossBarController's NEARLY_DEAD on
     purpose — the bar going hot IS this, rather than a second tell nobody was
     taught. Modest numbers: the last quarter of a Tank should be the hardest
     quarter, not a different creature. ]]
local ENRAGE_FRACTION = 0.25
local ENRAGE_SPEED = 1.10
local ENRAGE_TEMPO = 0.62 -- multiplier on every cooldown, so it acts oftener

local random = Random.new()

local SWING_CAMERA_IMPULSE = table.freeze({
	position = Vector3.new(0, -0.6, 1.1),
	rotation = Vector3.new(-16, 5, 0),
	decay = 4,
})

type State = {
	phase: string,
	phaseTime: number,
	nextScan: number,
	nextSwing: number,
	nextRock: number,
	nextRoar: number,
	nextFootstep: number,
	swung: boolean,
	--[[ Whether the swing that already resolved this phase reached anybody. Has
	     to be carried across frames rather than recomputed at the end of the
	     recovery: by then the survivor who dodged has moved further, and one who
	     walked back in would retroactively cancel a window they had already
	     earned. ]]
	connected: boolean,
	-- Which arm the next swing is with: one, and then the other.
	leftNext: boolean,
	nextExposure: number,
	target: Player?,
	mark: Player?, -- whom the rock in its hands is for: see rockMark
	rock: BasePart?,
	rockFrom: Vector3,
	rockLife: number,
	--[[ This body's own hit, which is the definition's unless it is an Apex. See
	     Support.eliteOf: the swing and the rock read the config directly, so the
	     elite multiplier has to be resolved once here or it never applies to the
	     two things a Tank actually kills anybody with. ]]
	damage: number,
	--[[ This body's opening, and the clock it runs out on. See OPENINGS. The
	     deadline is absolute rather than counted down so nothing has to remember
	     to tick it. ]]
	opening: string,
	openingUntil: number,
	tempo: number,
	enraged: boolean,
	stuckClock: number,
	stuckSamples: number,
	lastDistance: number,
	ignore: { Instance },
	probe: RaycastParams,
}

-- Weak keys: a Tank despawned rather than killed never reaches onDeath.
local states = (setmetatable({}, { __mode = "k" }) :: any) :: { [Model]: State }

local function ensure(model: Model): State
	local state = states[model]
	if not state then
		local probe = RaycastParams.new()
		probe.FilterType = Enum.RaycastFilterType.Exclude
		probe.FilterDescendantsInstances = { model }
		probe.IgnoreWater = true
		probe.RespectCanCollide = false

		state = {
			phase = PHASE.Pursue,
			phaseTime = 0,
			nextScan = 0,
			nextSwing = 0,
			nextRock = os.clock() + ROCK_INTERVAL_MIN,
			nextRoar = 0,
			nextFootstep = 0,
			swung = false,
			connected = false,
			leftNext = false,
			nextExposure = 0,
			damage = ATTACK.damage,
			opening = OPENING.Charge,
			openingUntil = 0,
			tempo = 1,
			enraged = false,
			target = nil,
			mark = nil,
			rock = nil,
			rockFrom = Vector3.zero,
			rockLife = 0,
			stuckClock = 0,
			stuckSamples = 0,
			lastDistance = math.huge,
			ignore = { model },
			probe = probe,
		}
		states[model] = state
	end
	return state
end

--[[
	How fast this body should be moving.

	Every place that writes WalkSpeed goes through here, and that is the whole
	reason it exists: the three that used to write DEFINITION.runSpeed straight
	were quietly undoing the elite tier's multiplier every time the Tank finished
	a swing. That was a no-op only because the Apex tier's speed happens to be
	1.0 — it would not have stayed one, and the enrage below would have been
	eaten by it within a second of landing.

	`allowStalk` is false for the anti-stuck path: a Tank that has given up on
	pathing is already the worst state this encounter has, and it does not get to
	be slow on top of it.
]]
local function cruiseSpeed(model: Model, state: State, allowStalk: boolean): number
	local speed = Support.scaledSpeed(model, DEFINITION.runSpeed)
	if state.enraged then
		speed *= ENRAGE_SPEED
	end
	if allowStalk and state.opening == OPENING.Stalk and os.clock() < state.openingUntil then
		speed *= STALK_SPEED
	end
	return speed
end

--[[ The multiplier on every cooldown this body waits out: its own tempo, halved
     again once it is enraged. ]]
local function cadence(state: State): number
	local factor = state.tempo
	if state.enraged then
		factor *= ENRAGE_TEMPO
	end
	return factor
end

--[[ Crosses into the enrage once, at a quarter health, and never back. Faster,
     acting oftener, and it says so — the roar is the audible half of the tell
     the boss bar is already showing. ]]
local function checkEnrage(model: Model, brain: any, state: State, root: BasePart)
	if state.enraged then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.MaxHealth <= 0 then
		return
	end
	if humanoid.Health / humanoid.MaxHealth > ENRAGE_FRACTION then
		return
	end

	state.enraged = true
	state.nextRoar = 0
	--[[ The stalk is over whatever its clock says. A Tank cannot be quietly
	     sneaking up on a team that has already taken three quarters of it off. ]]
	state.openingUntil = 0
	--[[ Pulled in rather than reset, so enraging does not GRANT a rock to a Tank
	     that has just thrown one. ]]
	state.nextRock = math.min(state.nextRock, os.clock() + ROCK_INTERVAL_MIN * cadence(state))

	--[[ Only in Pursue. Swing and Tear hold WalkSpeed at zero on purpose and
	     writing over that mid-attack slides the Tank out of its own animation;
	     backToPursue reads the new speed the moment the attack ends. ]]
	if state.phase == PHASE.Pursue and humanoid.WalkSpeed > 0 then
		humanoid.WalkSpeed = cruiseSpeed(model, state, true)
	end
	Support.playSound("TankRoar", root)
	-- Its fists are busy in every other phase, and go on with that.
	if state.phase == PHASE.Pursue then
		Support.also(brain, if root.AssemblyLinearVelocity.Magnitude > 14 then "bellow" else "roar")
	end
end

local function nearestSurvivor(root: BasePart): (Player?, BasePart?)
	local survivors: any = Registry.find("SurvivorService")
	if not survivors then
		return nil, nil
	end

	local origin = root.Position
	local best: Player? = nil
	local bestRoot: BasePart? = nil
	local bestDistance = math.huge

	for _, player in survivors:getAliveSurvivors() do
		local _, victimRoot = Support.rootOf(player)
		if victimRoot then
			local distance = (victimRoot.Position - origin).Magnitude
			if distance < bestDistance and distance <= DEFINITION.sightRange then
				bestDistance = distance
				best = player
				bestRoot = victimRoot
			end
		end
	end

	return best, bestRoot
end

-- ─── the rock ────────────────────────────────────────────────────────────────

--[[
	Whom the next rock is for: the furthest one it can see, of those who are on their feet.

	It walks after whoever is nearest, and it used to throw at that one too. So while it chased one
	of three, the other two stood where they were and shot, and nothing ever came their way. With
	this, distance is no answer for anybody. Alone there is only one to throw at, and it is thrown
	from as far and as often as ever.
]]
local function rockMark(root: BasePart, state: State): Player?
	local survivors: any = Registry.find("SurvivorService")
	if not survivors then
		return nil
	end
	local best: Player? = nil
	local bestDistance = ROCK_MIN_RANGE
	for _, player in survivors:getAliveSurvivors() do
		local character, victimRoot = Support.rootOf(player)
		if not character or not victimRoot or survivors:isIncapacitated(player) then
			continue
		end
		local distance = (victimRoot.Position - root.Position).Magnitude
		if distance < bestDistance or distance > ROCK_MAX_RANGE then
			continue
		end
		state.ignore[2] = character
		if RaycastUtil.hasLineOfSight(root.Position, victimRoot.Position, state.ignore) then
			best, bestDistance = player, distance
		end
		state.ignore[2] = nil
	end
	return best
end

local function destroyRock(state: State)
	local rock = state.rock
	if rock then
		rock:Destroy()
		state.rock = nil
	end
end

--[[
	A burst rock, put out of the fight but not destroyed yet.

	Its dust and its streak are children of the core, and destroying an
	emitter takes every puff it has in the air with it: the plume hanging
	along the last second or two of the arc blinked out in the impact frame,
	and on open ground nothing was left where it landed but the sound. So it
	is hidden, pinned and moved to where it hit; the streak stops drawing; the
	dust throws one cloud there and stops; and the rock goes once the last puff
	has faded (ROCK_SETTLE_TIME). It is no longer state.rock, so stepRock never
	sees it again. Only the impact does this: a Tank that dies or is removed
	still takes its rock with it at once (destroyRock).

	It is set down upright, lifted off what it hit by half the core along that
	surface's normal, so the dust's box rests on the floor, or against the wall,
	in the open. Moved there as it tumbled, with its middle on the hit, half the
	box was inside the floor, and so was every puff born in that half.

	The cloud is then made to hang where it landed. It is born all through the
	box rather than on its faces: an invisible rock hides nothing born inside
	it, and Roblox does not say which faces a box's surface emits from (see
	dressRock), so with only the Top face it would have started a full core
	over the floor. It drifts up, which on an upright box is straight up,
	except under a ceiling, where it drifts down and away from it rather than
	spending the cloud's top inside the roof. And nothing pulls on it any more: where a puff is born and which way it starts
	out are settled as it is made, but the acceleration acts on every puff
	still in the air, so the plume along the arc stops sinking too. Cloud and
	plume hang where they are until they fade.
]]
local function retireRock(state: State, position: Vector3, normal: Vector3)
	local rock = state.rock
	if not rock then
		return
	end
	state.rock = nil
	local trail = rock:FindFirstChildOfClass("Trail")
	if trail then
		-- First, so moving the rock to the hit below draws no last stretch of streak.
		trail.Enabled = false
	end
	rock.Anchored = true
	rock.CFrame = CFrame.new(position + normal * (ROCK_CORE * 0.5))
	rock.Transparency = 1
	rock.CastShadow = false
	for _, descendant in rock:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Transparency = 1
			descendant.CastShadow = false
		end
	end
	local dust = rock:FindFirstChildOfClass("ParticleEmitter")
	if dust then
		dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		dust.EmissionDirection = if normal.Y < -0.5 then Enum.NormalId.Bottom else Enum.NormalId.Top
		dust.Acceleration = Vector3.zero
		dust:Emit(ROCK_DUST_IMPACT)
		dust.Enabled = false
	end
	Debris:AddItem(rock, ROCK_SETTLE_TIME)
end

--[[ Where a held rock sits: over the Tank's head, a little in front of it,
     with its +Z side turned toward where the Tank is facing. That is the side
     the chunk's road is tipped to and its rebar comes out of, so whoever it is
     aiming at is looking at the yellow line. It has to turn with the Tank: held
     square to the world it slid round the Tank's head as the Tank aimed. ]]
local function heldFrame(root: BasePart, facing: Vector3): CFrame
	local at = root.Position + Vector3.new(0, ROCK_SIZE * 0.9, 0) + facing * 2
	local flat = Vector3.new(facing.X, 0, facing.Z)
	if flat.Magnitude < 1e-3 then
		return CFrame.new(at)
	end
	-- lookAt points -Z at its target, so aiming it back from the target puts +Z forward.
	return CFrame.lookAt(at, at - flat.Unit)
end

--[[ Where the rock is while it is torn out: in the road before the Tank until the hands have
     it, up with them, and over its head well before it is thrown. The times are those of the
     act (Config/InfectedPoses/Tank.lua, throw). ]]
local ROCK_GIVES = 0.4 -- seconds into the tear at which the road lets go
local ROCK_UP = 0.74 -- and at which it is overhead
local function tornFrame(root: BasePart, facing: Vector3, since: number): CFrame
	local held = heldFrame(root, facing)
	local u = math.clamp((since - ROCK_GIVES) / (ROCK_UP - ROCK_GIVES), 0, 1)
	if u >= 1 then
		return held
	end
	local flat = Vector3.new(facing.X, 0, facing.Z)
	local ahead = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	local low = held.Rotation
		+ root.Position
		+ ahead * 5.5
		- Vector3.new(0, root.Size.Y * 1.5 - ROCK_CORE * 0.1, 0)
	return low:Lerp(held, u * u * (3 - 2 * u))
end

--[[ `normal` is the hit surface's (straight up for a rock that ran out of
     time in the air), and only places the burst rock's dust
     (retireRock); the blast and the sound go off at `position` itself. ]]
local function detonateRock(model: Model, state: State, position: Vector3, normal: Vector3)
	local rock = state.rock
	if not rock then
		return
	end
	retireRock(state, position, normal)

	local damageService: any = Registry.find("DamageService")
	if damageService then
		-- Radial, sightline-checked, and falling off to nothing at the rim: cover
		-- is a real answer to a rock, which is what makes the Tank a movement
		-- problem rather than a pure damage race.
		damageService:applyExplosion(
			position,
			ROCK_BLAST_RADIUS,
			state.damage,
			Types.newDamageContext({
				attackerModel = model,
				damageType = Enums.DamageType.Explosive,
				region = Enums.HitRegion.Torso,
				hitPosition = position,
				direction = Vector3.yAxis,
			})
		)
	end

	local audio: any = Registry.find("AudioService")
	if audio then
		audio:play("Impact", "Concrete", position)
	end
end

--[[
	Steps the rock in flight from the Tank's own update, so a projectile never
	costs a RunService connection of its own. The segment between where it was and
	where it is now is raycast, which catches a hit on a wall or a survivor the
	frame it happens regardless of how fast the rock is moving.
]]
local function stepRock(model: Model, state: State, dt: number)
	local rock = state.rock
	if not rock or rock.Anchored then
		return -- still being held; the throw has not happened yet
	end

	state.rockLife += dt
	local position = rock.Position
	local delta = position - state.rockFrom
	local travelled = delta.Magnitude

	if travelled > 0.05 then
		local hit = Workspace:Raycast(state.rockFrom, delta, state.probe)
		if hit then
			detonateRock(model, state, hit.Position, hit.Normal)
			return
		end
	end

	state.rockFrom = position
	if state.rockLife >= ROCK_LIFETIME then
		-- Out of time in mid-air, over a pit or the void: no surface, so it settles as if on a floor.
		detonateRock(model, state, position, Vector3.yAxis)
	end
end

--[[ The core's own look, which nobody sees: Assets/TankRockModel builds a torn
     chunk of road round it and hides it. It is what is left to throw if that
     ever fails (dressRock). ]]
local ROCK_COLOR = Color3.fromRGB(118, 116, 110)

--[[ Dust, from the core's surface, which lies a little under the chunk's own. A
     few puffs a second while it is held, as if it is crumbling in the Tank's
     hands, and a plume once it is thrown. The plume marks the arc, and the arc
     is what lets a survivor read an incoming rock. ]]
local ROCK_DUST_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local ROCK_DUST_COLOR = ColorSequence.new(Color3.fromRGB(170, 160, 144), Color3.fromRGB(124, 116, 102))
local ROCK_DUST_HELD = 5 -- puffs a second while held
local ROCK_DUST_FLYING = 40 -- and in flight
local ROCK_DUST_BURST = 12 -- shaken off at the moment of release
--[[ The faint streak behind a thrown rock, in studs across. Its two attachments
     sit inside the core, so the streak seems to come out of the back of the rock
     rather than from a point beside it. ]]
local ROCK_TRAIL_WIDTH = 2.6

--[[ Everything that makes the core look like a torn chunk: the road, the
     concrete and the dirt (TankRockModel), the dust and the streak. Built
     before the core is parented, so the whole rock reaches the clients in one
     piece. A chunk that will not build leaves the bare core, a cube of
     concrete that flies and hits exactly the same. ]]
local function dressRock(rock: BasePart)
	local dressed, why = pcall(TankRockModel.dress, rock)
	if not dressed then
		warn("[Tank] the rock is a plain cube: " .. tostring(why))
	end

	--[[ Off the core's surface rather than out of its middle, where a held
	     rock would bury most of its own dust, drifting away and then sinking.
	     Roblox does not say whether a box emitting from its surface uses every
	     face or only its EmissionDirection face. Bottom makes the second case
	     look right too: grit falls out from under a held rock, which is what
	     crumbling looks like. World-space puffs, so in flight the rock leaves
	     them behind as a plume. LightInfluence is set rather than left, because
	     Instance.new makes an emitter fully self-lit. Lit by the scene, but not
	     all the way: at night it still reads, without glowing. The cloud a
	     rock bursts into changes the shape, the direction and the fall: see
	     retireRock. ]]
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Texture = ROCK_DUST_TEXTURE
	dust.Color = ROCK_DUST_COLOR
	dust.LightEmission = 0
	dust.LightInfluence = 0.65
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(1, 3.4),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = ROCK_DUST_LIFETIME
	dust.Speed = NumberRange.new(1, 3)
	dust.Drag = 1.5
	dust.Acceleration = Vector3.new(0, -4, 0)
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-40, 40)
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	dust.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	dust.EmissionDirection = Enum.NormalId.Bottom
	dust.Rate = ROCK_DUST_HELD
	dust.Parent = rock

	--[[ The streak, off until the throw: see throwRock. FaceCamera turns the
	     ribbon to face the camera at every point, so the tumble cannot roll it
	     edge-on and pinch it to a thread. ]]
	local upper = Instance.new("Attachment")
	upper.Name = "TrailTop"
	upper.Parent = rock
	upper.Position = Vector3.new(0, ROCK_TRAIL_WIDTH * 0.5, 0)
	local lower = Instance.new("Attachment")
	lower.Name = "TrailBottom"
	lower.Parent = rock
	lower.Position = Vector3.new(0, -ROCK_TRAIL_WIDTH * 0.5, 0)
	local trail = Instance.new("Trail")
	trail.Name = "Trail"
	trail.Attachment0 = upper
	trail.Attachment1 = lower
	trail.FaceCamera = true
	trail.Lifetime = 0.35
	trail.Color = ColorSequence.new(Color3.fromRGB(164, 154, 138))
	trail.Transparency = NumberSequence.new(0.7, 1)
	trail.WidthScale = NumberSequence.new(1, 0.35)
	trail.LightEmission = 0
	trail.LightInfluence = 0.65
	trail.Enabled = false
	trail.Parent = rock
end

--[[ A rock at `frame`, shedding dust, in nobody's hands yet. For tearRock, and
     for Round/ModelLineup, which stands one up to be looked at. ]]
local function buildRock(frame: CFrame): BasePart
	local rock = Instance.new("Part")
	rock.Name = "FL_TankRock"
	rock.Size = Vector3.one * ROCK_CORE
	rock.CFrame = frame
	rock.Color = ROCK_COLOR
	rock.Material = Enum.Material.Concrete
	rock.TopSurface = Enum.SurfaceType.Smooth
	rock.BottomSurface = Enum.SurfaceType.Smooth
	rock.Anchored = true
	rock.CanCollide = false
	rock.CanQuery = false
	rock.CanTouch = false
	rock.CastShadow = true
	rock.Locked = true
	rock.CollisionGroup = "Debris"
	dressRock(rock)
	return rock
end

local function tearRock(_model: Model, root: BasePart, state: State)
	--[[ Built at the spot stepTear holds it, worked out the same way. stepTear
	     does not move it until the next frame, and a rock left where a new part
	     starts would sit at the world's origin for that frame, shedding dust. ]]
	local rock = buildRock(tornFrame(root, root.CFrame.LookVector, 0))
	rock.Parent = Workspace

	state.rock = rock
	state.rockLife = 0
	state.rockFrom = root.Position
	--[[ The backstop, for a rock nothing else ever removes: the tear, the
	     longest flight, the settle a burst rock waits out (retireRock), and a
	     second to spare. Without the settle it fired before a rock that burst
	     on ROCK_LIFETIME had finished settling, taking its cloud with it. ]]
	Debris:AddItem(rock, ROCK_TEAR_TIME + ROCK_LIFETIME + ROCK_SETTLE_TIME + 1)
end

local function throwRock(model: Model, _root: BasePart, state: State, targetRoot: BasePart)
	local rock = state.rock
	if not rock then
		return
	end

	local origin = rock.Position
	local lead = targetRoot.AssemblyLinearVelocity * ROCK_LEAD
	local aim = targetRoot.Position + Vector3.new(lead.X, 0, lead.Z)
	local delta = aim - origin
	local flight = math.clamp(delta.Magnitude / ROCK_SPEED, ROCK_MIN_FLIGHT, ROCK_MAX_FLIGHT)

	-- Solve the launch velocity that lands on `aim` after `flight` seconds under
	-- the world's gravity. This is what gives the throw its arc instead of a flat
	-- line, and the arc is what makes an incoming rock readable.
	local gravity = Vector3.new(0, -Workspace.Gravity, 0)
	local velocity = (delta - gravity * (0.5 * flight * flight)) / flight

	rock.Anchored = false
	--[[ Server-owned in flight. Left to the default it belonged to the nearest
	     player — very often the one it was thrown AT — who could then steer the
	     rock they were meant to be dodging, and whose simulation the velocity
	     below would have been arguing with. Before the velocity, so the throw is
	     simulated by the machine that decided it. ]]
	pcall(function()
		rock:SetNetworkOwner(nil)
	end)
	rock.AssemblyLinearVelocity = velocity
	rock.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), math.random(-6, 6), math.random(-6, 6))
	state.rockFrom = origin
	state.rockLife = 0
	-- The rock must not detonate on the arm that threw it.
	state.probe.FilterDescendantsInstances = { model, rock }

	--[[ Out of its hands, so the dust is let loose: a burst as it goes, a plume
	     for the rest of the flight, and the streak switched on only now. While
	     held, the rock swings round with every turn the Tank makes to aim, and a
	     trail drawn then would scribble those turns in the air in front of it. ]]
	local dust = rock:FindFirstChildOfClass("ParticleEmitter")
	if dust then
		dust.Rate = ROCK_DUST_FLYING
		dust:Emit(ROCK_DUST_BURST)
	end
	local trail = rock:FindFirstChildOfClass("Trail")
	if trail then
		trail.Enabled = true
	end
end

-- ─── phases ──────────────────────────────────────────────────────────────────

--[[ Opens or closes the window. Written rather than cleared, for the reason the
     Metallic gives: 1 is "no window" and nothing downstream should have to treat
     nil as a special case. InfectedService multiplies incoming damage by it and
     BossBarController prints EXPOSED off it, so this one line is the whole
     mechanic on both sides of the wire. ]]
local function setVulnerable(model: Model, multiplier: number)
	model:SetAttribute(Attributes.Infected.Vulnerable, multiplier)
end

local function backToPursue(model: Model, brain: any, state: State)
	state.phase = PHASE.Pursue
	state.phaseTime = 0
	state.swung = false
	state.connected = false
	setVulnerable(model, 1)

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = cruiseSpeed(model, state, true)
	end
	Support.resumeBrain(brain)
end

local function stepPursue(model: Model, brain: any, state: State, root: BasePart, dt: number, now: number)
	-- It has just lost another quarter and is staggering from it (InfectedService): it begins nothing.
	if Support.isStaggered(brain) then
		return
	end

	--[[ No roar for as long as the stalk lasts, and the FIRST thing it does when
	     that runs out is roar — the opening's whole payoff is the moment a team
	     finds out how close it already is. ]]
	if now >= state.nextRoar and now >= state.openingUntil then
		state.nextRoar = now + ROAR_INTERVAL
		Support.playSound("TankRoar", root)
		-- At a run its fists are its front legs: it roars without standing up.
		Support.also(brain, if root.AssemblyLinearVelocity.Magnitude > 14 then "bellow" else "roar")
		--[[ Spent. Without this the stalk keeps slowing it down for as long as
		     its clock runs, which would be a Tank that roars and then ambles. ]]
		state.openingUntil = 0
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.WalkSpeed > 0 then
			humanoid.WalkSpeed = cruiseSpeed(model, state, true)
		end
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.MoveDirection.Magnitude > 0.1 and now >= state.nextFootstep then
		-- Footsteps are how a Tank is located through a wall. They are on the
		-- movement state rather than on a timer so a stationary Tank is silent.
		state.nextFootstep = now + FOOTSTEP_INTERVAL
		Support.playSound("TankFootstep", root)
	end

	if now >= state.nextScan then
		state.nextScan = now + SCAN_INTERVAL
		local target = nearestSurvivor(root)
		state.target = target
		Support.setBrainTarget(brain, if target then target.Character else nil)
	end

	local target = state.target
	local character, targetRoot = Support.rootOf(target)
	if not target or not character or not targetRoot then
		Support.deny(brain, "Far")
		return
	end

	local distance = (targetRoot.Position - root.Position).Magnitude

	-- Progress check. A Tank that cannot find a path is worse than no Tank at
	-- all, so failing to close is treated as a fault and answered directly.
	state.stuckClock += dt
	if state.stuckClock >= STUCK_SAMPLE then
		state.stuckClock = 0
		if distance > SWING_REACH and distance > state.lastDistance - STUCK_PROGRESS then
			state.stuckSamples += 1
		else
			state.stuckSamples = 0
		end
		state.lastDistance = distance

		if state.stuckSamples >= STUCK_SAMPLES_TO_GIVE_UP then
			state.stuckSamples = 0
			Support.pauseBrain(brain)
			if humanoid then
				humanoid.WalkSpeed = cruiseSpeed(model, state, false)
				humanoid.AutoRotate = true
			end
			state.phase = PHASE.Direct
			state.phaseTime = 0
			Support.playSound("TankRoar", root)
			return
		end
	end

	if distance <= SWING_REACH and now >= state.nextSwing then
		Support.pauseBrain(brain)
		Support.telegraph(brain, ATTACK.windup)
		Support.act(brain, if state.leftNext then "swingLeft" else "swing", ATTACK.windup)
		state.leftNext = not state.leftNext
		--[[ A grunt as the arms go up, which is all the warning there is for
		     somebody with their back to it. A stalking Tank gives it as well,
		     though it has said nothing until now: nobody can dodge a throw across
		     the room that came without a sound. ]]
		Support.playSound("TankSwing", root)
		if humanoid then
			humanoid.WalkSpeed = 0
		end
		state.phase = PHASE.Swing
		state.phaseTime = 0
		state.swung = false
		return
	end

	local why = if distance <= SWING_REACH then "NotYet" else "Far"
	if distance >= ROCK_MIN_RANGE and distance <= ROCK_MAX_RANGE then
		-- With no more than one look's time to go, it is for a clear throw that it waits, not for the rock.
		why = if state.rock or state.nextRock - now > SCAN_INTERVAL then "NotYet" else "NoWay"
	end
	Support.deny(brain, why)

	if now >= state.nextRock and not state.rock then
		local mark = rockMark(root, state)
		if not mark then
			state.nextRock = now + SCAN_INTERVAL -- a ray for each of them: not on every frame
			return
		end
		state.mark = mark
		Support.pauseBrain(brain)
		Support.telegraph(brain, ROCK_TEAR_TIME)
		Support.act(brain, "throw", ROCK_TEAR_TIME)
		if humanoid then
			humanoid.WalkSpeed = 0
		end
		tearRock(model, root, state)
		Support.playSound("TankRoar", root)
		state.phase = PHASE.Tear
		state.phaseTime = 0
	end
end

-- How long it stands open after a swing at nobody.
local function exposedWindow(state: State): number
	return if state.enraged then EXPOSED_TIME * EXPOSED_ENRAGE else EXPOSED_TIME
end

local function stepSwing(model: Model, brain: any, state: State, root: BasePart, dt: number)
	local _, targetRoot = Support.rootOf(state.target)
	if targetRoot and state.phaseTime < ATTACK.windup then
		-- Tracking during the wind-up, at turnSpeed. 150 degrees a second is fast
		-- enough that standing still is fatal and slow enough that running past
		-- its shoulder is not.
		Support.faceTowards(brain, root, targetRoot.Position, dt)
	end

	if state.phaseTime < ATTACK.windup then
		return
	end

	if not state.swung then
		state.swung = true
		state.nextSwing = os.clock() + ATTACK.cooldown * cadence(state)

		--[[ A stalk is spent the moment it connects, whatever its clock says, and
		     the roar it was holding lands on the way out of the swing. Getting hit
		     by something you heard only as its arms went up, and THEN hearing what
		     it is, is the whole payoff; staying quiet and 38% slower after that is
		     just a Tank you outrun. ]]
		if state.openingUntil > 0 then
			state.openingUntil = 0
			state.nextRoar = 0
		end

		state.connected = false
		local survivors: any = Registry.find("SurvivorService")
		if survivors then
			local origin = root.Position
			local facing = root.CFrame.LookVector
			for _, player in survivors:getAliveSurvivors() do
				local character, victimRoot = Support.rootOf(player)
				if not character or not victimRoot then
					continue
				end

				local delta = victimRoot.Position - origin
				local distance = delta.Magnitude
				if distance > SWING_REACH or distance < 0.05 then
					continue
				end
				if math.deg(math.acos(math.clamp(delta.Unit:Dot(facing), -1, 1))) > SWING_HALF_ANGLE then
					continue
				end

				state.connected = true
				Support.damage(model, character, victimRoot, origin, state.damage)
				local away = Vector3.new(delta.X, 0, delta.Z)
				local heading = if away.Magnitude > 0.05 then away.Unit else facing
				Support.launch(
					victimRoot,
					heading * LAUNCH_SPEED + Vector3.new(0, LAUNCH_LIFT, 0),
					LAUNCH_OWNERSHIP_TIME
				)
				Remotes.Event.CameraImpulse:FireClient(player, SWING_CAMERA_IMPULSE)
			end
		end
	end

	if state.phaseTime < ATTACK.windup + SWING_RECOVER then
		return
	end

	--[[ It swung at nobody. Read once, here, off what the swing itself measured
	     rather than off where anyone is standing now — see State.connected.

	     The cooldown is checked at the moment the window would OPEN rather than
	     when it closes, so a Tank that whiffs three times inside eight seconds
	     pays for the first one only. That is the difference between rewarding a
	     dodge and rewarding a lap of the room. ]]
	local now = os.clock()
	if not state.connected and now >= state.nextExposure then
		state.nextExposure = now + EXPOSED_COOLDOWN
		state.phase = PHASE.Exposed
		state.phaseTime = 0
		Support.act(brain, "exposed", exposedWindow(state))
		setVulnerable(model, EXPOSED_MULTIPLIER)
		--[[ Its own cue rather than the roar, and no on-screen announcement. The
		     Metallic announces its overheat because a team meets one twice a
		     round at most; Tanks arrive on three waves and in packs, and a line
		     of text every time one misses would be noise inside the fight it is
		     supposed to be read during. The boss bar already prints EXPOSED. ]]
		Support.playSound("TankStagger", root)
		return
	end

	backToPursue(model, brain, state)
end

--[[ Rooted and wide open. The brain is still paused and WalkSpeed is still 0
     from the entry into the swing, so there is nothing to hold down — this phase
     only has to decide when it is over. ]]
local function stepExposed(model: Model, brain: any, state: State)
	if state.phaseTime >= exposedWindow(state) then
		backToPursue(model, brain, state)
	end
end

local function stepTear(model: Model, brain: any, state: State, root: BasePart, dt: number)
	local rock = state.rock
	local _, targetRoot = Support.rootOf(state.mark)

	if not rock or not targetRoot then
		destroyRock(state)
		state.nextRock = os.clock() + ROCK_INTERVAL_MIN * cadence(state)
		backToPursue(model, brain, state)
		return
	end

	Support.faceTowards(brain, root, targetRoot.Position, dt)
	local facing = root.CFrame.LookVector

	-- Held overhead through the whole tell, turning with the Tank (heldFrame). The
	-- rock being visible in its hands before it leaves them is the only reason a
	-- survivor can react to one.
	rock.CFrame = tornFrame(root, facing, state.phaseTime)

	if state.phaseTime < ROCK_TEAR_TIME then
		return
	end

	throwRock(model, root, state, targetRoot)
	state.nextRock = os.clock() + random:NextNumber(ROCK_INTERVAL_MIN, ROCK_INTERVAL_MAX) * cadence(state)
	backToPursue(model, brain, state)
	Support.act(brain, "threw")
end

--[[ Pathing gave up, so it walks the straight line and jumps anything low enough
     to jump. A Tank standing still against a crate is the single worst outcome in
     this encounter — worse than one that arrives too early. ]]
local function stepDirect(model: Model, brain: any, state: State, root: BasePart, now: number)
	local _, targetRoot = Support.rootOf(state.target)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not targetRoot or not humanoid then
		backToPursue(model, brain, state)
		return
	end

	local flat =
		Vector3.new(targetRoot.Position.X - root.Position.X, 0, targetRoot.Position.Z - root.Position.Z)
	if flat.Magnitude > 0.05 then
		local heading = flat.Unit

		-- brain:moveTo is the sanctioned way for a special to drive a paused body:
		-- it throttles the MoveTo re-issue and drops the path the brain could not
		-- finish, which is the whole reason we are here.
		if brain and typeof(brain.moveTo) == "function" then
			brain:moveTo(targetRoot.Position)
		else
			humanoid:Move(heading, false)
		end

		local blocked =
			Workspace:Raycast(root.Position + Vector3.new(0, 1, 0), heading * DIRECT_PROBE, state.probe)
		if blocked then
			--[[ A Tank does not climb over a crate it can walk through. Every
			     step against one is a swing's worth at DamageScale.Crush, so a
			     fence or a crate a designer made breakable is gone in a moment
			     and the Tank keeps walking; anything that does not give is
			     jumped, as before. ]]
			local destruction: any = Registry.find("DestructionService")
			local smashed = destruction ~= nil
				and typeof(destruction.hit) == "function"
				and destruction:hit(blocked.Instance, blocked.Position, heading, state.damage, "Crush")
			if not (smashed and not blocked.Instance.CanCollide) then
				humanoid.Jump = true
			end
		end
	end

	if humanoid.MoveDirection.Magnitude > 0.1 and now >= state.nextFootstep then
		state.nextFootstep = now + FOOTSTEP_INTERVAL
		Support.playSound("TankFootstep", root)
	end

	if flat.Magnitude <= SWING_REACH or state.phaseTime >= DIRECT_TIME then
		state.lastDistance = math.huge
		backToPursue(model, brain, state)
	end
end

-- ─── module surface ──────────────────────────────────────────────────────────

local Tank = {}

function Tank.onSpawn(model: Model, brain: any)
	local state = ensure(model)
	state.ignore[1] = model
	state.probe.FilterDescendantsInstances = { model }
	state.damage = Support.scaledDamage(model, ATTACK.damage)
	--[[ This module's swing IS the Tank's attack on a survivor — the arc, the
	     cadence and the Exposed window all live here — so the brain's common
	     claw stands down for survivors. Without this it landed an extra
	     un-arced hit every cycle. It still smashes barricades. ]]
	if brain and typeof(brain.setClawsSurvivors) == "function" then
		brain:setClawsSurvivors(false)
	end
	--[[ Written on spawn, not left to the first swing. The rigs are pooled, so a
	     body could otherwise stand up still carrying the window the last Tank
	     died inside of. ]]
	setVulnerable(model, 1)

	local now = os.clock()

	--[[ The dice, and they are thrown exactly here: a body's opening and tempo
	     are decided when it stands up and never re-rolled, so a Tank does not
	     change its mind about what kind of Tank it is halfway through a fight. ]]
	state.opening = OPENINGS[random:NextInteger(1, #OPENINGS)]
	state.tempo = random:NextNumber(TEMPO_MIN, TEMPO_MAX)
	state.enraged = false
	state.openingUntil = if state.opening == OPENING.Stalk then now + STALK_TIME else 0

	if state.opening == OPENING.Artillery then
		-- Ready to throw as soon as it has a target in range and in sight.
		state.nextRock = 0
	elseif state.opening == OPENING.Charge then
		-- No rock at all through the arrival: this one is pure ground pressure.
		state.nextRock = now + ROCK_INTERVAL_MAX * cadence(state)
	else
		state.nextRock = now + ROCK_INTERVAL_MIN * cadence(state)
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		--[[ Through cruiseSpeed rather than straight off the definition. This
		     line runs AFTER InfectedService applied the elite's speed to the
		     Humanoid and would otherwise put it back — which for the Apex is a
		     no-op today (its multiplier is 1.0, on purpose: outrunning a Tank is
		     the counter) but would silently eat any future tier's. ]]
		humanoid.WalkSpeed = cruiseSpeed(model, state, true)
	end

	local root = RigUtil.getRoot(model)
	if root then
		--[[ A stalking Tank says nothing as it arrives and the roar is held until
		     its clock runs out; everything else announces itself on the spot. Its
		     footsteps are still there for anybody who is listening. ]]
		if state.opening == OPENING.Stalk then
			state.nextRoar = state.openingUntil
		else
			Support.playSound("TankRoar", root)
			Support.also(brain, "roar")
			state.nextRoar = now + ROAR_INTERVAL
		end
	end
	Support.setBrainTarget(brain, nil)
end

function Tank.onUpdate(model: Model, brain: any, dt: number)
	local state = states[model] or ensure(model)
	local root = RigUtil.getRoot(model)
	if not root then
		return
	end

	local now = os.clock()
	state.phaseTime += dt

	-- Checked in every phase: crossing the line mid-swing must still count.
	checkEnrage(model, brain, state, root)

	-- The rock flies on the Tank's clock, in every phase, so a throw is not
	-- cancelled by the Tank moving on to something else.
	stepRock(model, state, dt)

	if state.phase == PHASE.Swing then
		stepSwing(model, brain, state, root, dt)
	elseif state.phase == PHASE.Exposed then
		stepExposed(model, brain, state)
	elseif state.phase == PHASE.Tear then
		stepTear(model, brain, state, root, dt)
	elseif state.phase == PHASE.Direct then
		stepDirect(model, brain, state, root, now)
	else
		stepPursue(model, brain, state, root, dt, now)
	end
end

function Tank.onDeath(model: Model, brain: any, _ctx: any)
	-- Before the state check: a Tank killed mid-window must not leave a corpse
	-- (or a pooled rig after it) attributed as still taking double.
	setVulnerable(model, 1)

	local state = states[model]
	if state then
		-- A rock still in the air when the Tank dies goes with it: a detonation
		-- from a corpse's projectile reads as a bug even when it is fair.
		destroyRock(state)
		Support.resumeBrain(brain)
		states[model] = nil
	end

	local root = RigUtil.getRoot(model)
	if root then
		Support.playSound("TankRoar", root)
	end
end

--[[ A quiet removal drops a rock the Tank was holding and forgets its state,
     without the death roar. See InfectedService:despawn. FL_TankActive needs
     nothing here: it is recomputed from the live boss count, which despawn
     republishes on its way out. ]]
function Tank.onDespawn(model: Model, brain: any)
	local state = states[model]
	if state then
		destroyRock(state)
		Support.resumeBrain(brain)
		states[model] = nil
	end
end

Tank.buildRock = buildRock

return Tank
