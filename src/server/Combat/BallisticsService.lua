--!strict
--[[
	BallisticsService — where a trigger pull becomes a hit.

	The client fires the instant you click: muzzle flash, tracer, recoil, ammo
	count, all predicted locally so the gun feels connected to the mouse. None of
	that is a hit. This service decides what was actually struck, and it assumes
	every field in the packet is a lie until it survives GameConfig.HitValidation.

	── THE SHARED CONE ─────────────────────────────────────────────────────────
	Read Shared/Util/ShotPattern.lua's header first. The client sends ONE integer
	seed; both machines feed it to Random.new() and get the identical pellet
	spread, which is the only reason ten shotgun tracers land where the ten
	pellets resolved. That contract has two halves and this file owns the second:

	  * the seed does not come from the client. Each player has a base issued
	    here at join, and shot n's seed is ShotPattern.seedFor(base, n), counted
	    off the FireWeapon packets as they arrive. The client predicts the same
	    pattern and has no say in which one it gets.
	  * the spread does NOT come from the client. It is recomputed here, from the
	    weapon definition and the shooter's own accumulated bloom:

	        base   = isAiming and spreadAim or spreadHip
	        base  += spreadMoving          while the shooter is moving, but not in a slide
	        cone   = min(base + bloom, spreadMax)
	        cone  *= CrouchSpreadMultiplier while they are crouched, or in a slide
	        bloom += bloomPerShot          after the shot, capped at spreadMax
	        bloom -= bloomRecovery * dt    continuously since the last shot

	    WeaponController must mirror that formula exactly. If the two sides
	    disagree on the cone angle, the same seed produces different directions
	    and the deterministic-pattern guarantee is worth nothing. The resolved
	    cone is echoed back in the WeaponFired payload so remote clients can
	    reproduce it without guessing.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	A four-survivor firefight is up to 88 accepted shots a second, and a shotgun
	shot is up to fourteen pellets. A pellet is one pierce cast, plus a ray at each
	body the shooter's shot met, tested against that body alone, and a second
	pierce cast when that body has got behind something since (castPellet).
	Nothing in the hot loop allocates that it does not have to: the pierce
	predicate is a module-level function with no upvalues, the rate limiter is a
	fixed circular buffer, and effect replication is capped per shot and
	range-culled rather than broadcast.

	Melee weapons are not handled here at all — MeleeService owns fireMode
	"Melee", and a swing that arrived on this remote is dropped.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local DestructionConfig = require(Shared.Config.DestructionConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GoreConfig = require(Shared.Config.GoreConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Signal = require(Shared.Util.Signal)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local RigUtil = require(Shared.Util.RigUtil)
local ShotPattern = require(Shared.Util.ShotPattern)
local ShotSound = require(Shared.Util.ShotSound)
local Trove = require(Shared.Util.Trove)
local Types = require(Shared.Types)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local Habits = require(script.Parent.Parent.Security.Habits)
local PositionHistory = require(script.Parent.PositionHistory)

type WeaponDefinition = WeaponConfig.WeaponDefinition

--[[ Everything the server tracks about one shooter. Bloom lives here rather than
     on the character so switching weapons or dying does not hand the player a
     free reset of a cone they blew out a quarter of a second ago. ]]
type ShooterState = {
	rateTimes: { number }, -- circular buffer of the last N accepted shot times
	rateCursor: number,
	dueAt: { [string]: number }, -- when each gun's next shot is due, by weapon id
	bloom: number, -- degrees of cone added by recent shots
	bloomAt: number, -- when bloom was last brought up to date
	bloomWeaponId: string?,
	isAiming: boolean,
	seedBase: number, -- issued at join, published as Attributes.Player.ShotSeed
	shots: number, -- FireWeapon packets received, which numbers each shot's seed
	told: number, -- the last of them published as Attributes.Player.ShotsHeard
}

local BallisticsService = {}

--[[ (shooter: Player, weaponId: string, definition) — a shot the server accepted
     and resolved. Distinct from the WeaponFired remote beside it, which tells
     OTHER clients to draw a muzzle flash: this is for the server's own listeners,
     and CarryVisualService uses it to play the third-person shot animation on
     the character everyone is looking at. ]]
BallisticsService.fired = Signal.new()

--[[ (shooter: Player, hit: boolean): one shot whose rays have all been cast, and
     whether any of them hurt somebody. One per trigger pull, however many
     pellets, for StatsService's accuracy. Never said of a shot that turns into
     no ray at all: a rocket or a paintball still in the air, a swing, or one of
     the four Classic Tools. ]]
BallisticsService.resolved = Signal.new()

local VALIDATION = GameConfig.HitValidation

-- One slot per shot allowed in the window, so the check is a single compare
-- against the oldest of the last N shots. No table churn, no sorting, no drift.
local RATE_SLOTS = math.max(math.floor(VALIDATION.MaxShotsPerSecond), 1)
local RATE_WINDOW = 1.0

--[[
	How early a shot may reach the server for its gun's own rhythm, in seconds.

	The global rate cap lets an auto shotgun through at seven times its real fire
	rate, so the weapon's own rpm is enforced too. It used to be enforced as a
	GAP: a shot was refused when it came sooner than 0.85 of the gun's delay after
	the last one. No honest player's shots arrive like that. A client fires on
	whole frames, so a shot that fell due between two frames leaves late and the
	one after it leaves early (a 750 rpm gun at 60 frames a second goes 83 ms four
	times and then 67), and the network bunches them further. With the real client
	running against this file over 30 to 100 ms of delay, that rule threw away 3
	to 39 % of what an honest player fired: no damage, no hitmarker, nothing seen
	or heard by the team, and every shot drawn on the shooter's own screen as if
	it had happened. Even with no delay at all, alone in Studio, it cost a UMP-45
	7 % of its shots and an M4A1 19 %.

	So it is enforced as a RHYTHM. Every gun has a time its next shot is due,
	which each shot moves on by the gun's delay, and a shot may come this much
	before it. Time spent not firing is not saved up. Over any stretch nobody
	fires faster than the gun does; what is forgiven is the spacing inside it,
	about one bad moment on a phone's connection.
]]
local FIRE_EARLY = 0.3

--[[ How often a shooter is told how many shots have been dealt with, in seconds. It is
     also all that goes out, however many packets somebody sends. ]]
local HEARD_INTERVAL = 0.1

-- ShotPattern.seedFor's range. A seed outside it is not one this build issued.
local SEED_MIN = ShotPattern.SEED_MIN
local SEED_MAX = ShotPattern.SEED_MAX

-- Held-trigger intent, from the humanoid rather than from velocity, plus a
-- velocity fallback for being carried, shoved or falling. A shooter drifting at
-- walking-pace-over-ten is not "moving" for accuracy purposes.
local MOVE_INTENT_EPSILON = 0.1
local MOVING_SPEED_SQUARED = 9 -- (3 studs/s)^2

--[[
	Ten tracers from one shotgun blast read as one cone of light and cost ten
	remote events to draw it. Three is enough to sell the spread; index 1 is
	ShotPattern's guaranteed centre pellet, so the shot always draws where the
	crosshair was. Impacts are capped for the same reason — a wall full of pellet
	marks is worth something, ten remote events per trigger pull is not.
]]
local MAX_TRACER_EVENTS_PER_SHOT = 3
local MAX_IMPACT_EVENTS_PER_SHOT = 4

-- Effects beyond this are never sent. Same distance gore uses, for the same
-- reason: a firefight across the map must not cost a distant client anything.
local EFFECT_RADIUS = GoreConfig.Budget.CullDistance

local EPSILON = 1e-4
-- The longest a direction may be. One with 1e30 in it is a number on arrival, and no direction once it is made a unit of.
local LONGEST_WAY = 1e6

--[[ States in which a survivor cannot fire at all. Incapacitated is deliberately
     absent: being down means the pistol only, which is checked separately. ]]
local CANNOT_FIRE_STATES: { [string]: boolean } = {
	[Enums.SurvivorState.Dead] = true,
	[Enums.SurvivorState.Spectating] = true,
	[Enums.SurvivorState.LedgeHanging] = true,
	-- Pinned survivors cannot shoot their way out. That is the whole point of a
	-- pin: it costs the team a second player's attention to answer.
	[Enums.SurvivorState.Pinned] = true,
}

--[[ Roblox material -> AudioConfig.Impact key. Purely a naming bridge; the mix
     numbers all live in AudioConfig. ]]
local MATERIAL_SOUND: { [Enum.Material]: string } = {
	[Enum.Material.Concrete] = "Concrete",
	[Enum.Material.Brick] = "Concrete",
	[Enum.Material.Cobblestone] = "Concrete",
	[Enum.Material.Rock] = "Concrete",
	[Enum.Material.Slate] = "Concrete",
	[Enum.Material.Pavement] = "Concrete",
	[Enum.Material.Limestone] = "Concrete",
	[Enum.Material.Metal] = "Metal",
	[Enum.Material.DiamondPlate] = "Metal",
	[Enum.Material.CorrodedMetal] = "Metal",
	[Enum.Material.Foil] = "Metal",
	[Enum.Material.Wood] = "Wood",
	[Enum.Material.WoodPlanks] = "Wood",
	[Enum.Material.Glass] = "Glass",
	[Enum.Material.Ice] = "Glass",
	[Enum.Material.Water] = "Water",
	[Enum.Material.Grass] = "Dirt",
	[Enum.Material.LeafyGrass] = "Dirt",
	[Enum.Material.Ground] = "Dirt",
	[Enum.Material.Mud] = "Dirt",
	[Enum.Material.Sand] = "Dirt",
	[Enum.Material.Snow] = "Dirt",
}
local DEFAULT_MATERIAL_SOUND = "Concrete"

local shooters: { [Player]: ShooterState } = {}
local trove = Trove.new()
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[BallisticsService] " .. message)
end

local function isFiniteNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isFiniteVector(value: any): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local vector = value :: Vector3
	return isFiniteNumber(vector.X) and isFiniteNumber(vector.Y) and isFiniteNumber(vector.Z)
end

local function isValidSeed(seed: any): boolean
	return isFiniteNumber(seed) and seed >= SEED_MIN and seed <= SEED_MAX and math.floor(seed) == seed
end

local function stateFor(player: Player): ShooterState
	local state = shooters[player]
	if not state then
		state = {
			rateTimes = table.create(RATE_SLOTS, 0),
			rateCursor = 0,
			dueAt = {},
			bloom = 0,
			bloomAt = 0,
			bloomWeaponId = nil,
			isAiming = false,
			seedBase = ShotPattern.newBase(),
			shots = 0,
			told = 0,
		}
		shooters[player] = state
		player:SetAttribute(Attributes.Player.ShotSeed, state.seedBase)
	end
	return state :: ShooterState
end

--[[
	True when this shot fits under MaxShotsPerSecond. The slot about to be
	overwritten holds the Nth-most-recent shot; if that was under a second ago,
	N shots already landed inside the window and this one is dropped. Silently —
	an over-rate client is either lagging or cheating, and erroring at it tells a
	cheater exactly which check they tripped.
]]
local function admitRate(state: ShooterState, now: number): boolean
	local slot = (state.rateCursor % RATE_SLOTS) + 1
	if now - state.rateTimes[slot] < RATE_WINDOW then
		return false
	end
	state.rateTimes[slot] = now
	state.rateCursor = slot
	return true
end

--[[ Brings bloom up to the present. Switching weapons clears it: the cone
     belongs to the gun that blew it out, not to the player. ]]
local function decayBloom(state: ShooterState, definition: WeaponDefinition, now: number)
	if state.bloomWeaponId ~= definition.id then
		state.bloomWeaponId = definition.id
		state.bloom = 0
	else
		local elapsed = math.max(now - state.bloomAt, 0)
		state.bloom = math.max(state.bloom - definition.bloomRecovery * elapsed, 0)
	end
	state.bloomAt = now
end

local function isMoving(character: Model, humanoid: Humanoid): boolean
	if humanoid.MoveDirection.Magnitude > MOVE_INTENT_EPSILON then
		return true
	end
	local root = RigUtil.getRoot(character)
	if not root then
		return false
	end
	local velocity = root.AssemblyLinearVelocity
	return velocity.X * velocity.X + velocity.Z * velocity.Z > MOVING_SPEED_SQUARED
end

--[[ The cone, in degrees of half-angle. Pure read — call decayBloom first.

     The crouch multiplier is applied LAST, to the clamped total, so it tightens
     the movement penalty and the recoil bloom as well as the base — which is the
     whole reason to crouch behind an automatic. Read from the attribute rather
     than from anything the client sent: the server owns crouch, and WeaponController
     reads the same attribute so the crosshair cannot promise a cone this will not
     fire.

     A slide is a crouch that is going somewhere: it has the crouch's multiplier and
     none of the penalty for moving, because nobody is taking steps in one. Only a
     slide this server agreed to; the client goes by its own, which it asked for
     before it fired. ]]
local function coneFor(
	shooter: Player,
	state: ShooterState,
	definition: WeaponDefinition,
	character: Model,
	humanoid: Humanoid
): number
	local base = if state.isAiming then definition.spreadAim else definition.spreadHip
	local sliding = Attributes.get(shooter, Attributes.Player.IsSliding, false)
	if not sliding and isMoving(character, humanoid) then
		base += definition.spreadMoving
	end
	-- max() guards a definition whose spreadMax is under its own base spread:
	-- bloom may only ever widen the cone, never tighten it.
	local cone = math.min(base + state.bloom, math.max(definition.spreadMax, base))
	if sliding or Attributes.get(shooter, Attributes.Player.IsCrouching, false) then
		cone *= GameConfig.Survivor.CrouchSpreadMultiplier
	end
	return cone
end

--[[ Whether a round stops in another player: with friendly fire on, and in EVERY MAN FOR
     THEMSELVES, where nobody is a friend. One who cannot be hurt this moment (just back, or
     the calm) stops it too, and DamageService refuses the hit. ]]
local function playersStopRounds(): boolean
	return GameConfig.Survivor.FriendlyFireEnabled or Rivals.isOn()
end

--[[
	What one round does when it meets a surface. No upvalues, so this is created
	once for the whole server rather than per shot.

	  true   the round passes through, for one point of penetration, or for
	         nothing when passesFree below says so
	  false  the round stops here

	Corpses and what came off them return true unconditionally. GoreService sets
	CanQuery = false on them, which counts for nothing while they are falling and
	solid; and this covers the frame between a humanoid reaching zero and GoreService
	taking the body, during which a fresh corpse must not eat the bullet meant for
	the Common standing behind it.

	So does a Versus ghost (the "Ghost" group). Its root has to collide to walk
	the level, and a part that collides answers raycasts whatever its CanQuery
	says, so this is the line that keeps an invisible infected player from
	stopping a survivor's rounds. Ghosts used to borrow "Debris" and were let
	through by the test above; they have their own group now only so that a
	broken window stops them (see the server bootstrap's COLLISION_RULES).

	The same group test lets through a prop a blast has thrown, which flies in
	"Debris" for the Props.OwnershipSeconds after a blast throws it, in the
	air or lying where it fell (DestructionService.shove). It is
	still the map's own chair or crate, so unlike a corpse or a limb it costs
	a point of penetration to go through, and the hit loop still marks it and
	can break it; see passesFree.
]]
local function isPierceable(result: RaycastResult): boolean
	local instance = result.Instance
	local group = instance.CollisionGroup
	if group == "Debris" or group == "Gib" or group == "Ghost" then
		return true
	end

	local model, humanoid = RigUtil.getCharacterFromPart(instance)
	if not model or not humanoid then
		-- Scenery. Walls stop rounds; that is what makes cover mean anything.
		return false
	end
	if model:GetAttribute(Attributes.Infected.IsDead) == true or humanoid.Health <= 0 then
		return true
	end
	if Players:GetPlayerFromCharacter(model) then
		--[[
			A round stops in a teammate ONLY IF IT COULD HAVE HURT THEM.

			With friendly fire on, letting a rifle thread the whole team is how a
			tense mistake becomes a wipe, and that is what this rule was for.
			With it off — which is the shipped setting — DamageService returns a
			blocked result for that teammate, so the round did nothing to anybody
			and stopping it bought nothing. What it cost was the doorway: every
			rifle round and every shotgun pellet terminating in a friend's back,
			no damage to them, none to the horde behind them, no hitmarker, no
			blood and no impact effect. Just a tracer stopping short and the
			shooter being told off for it every four seconds.

			MeleeService reasons from the same premise and reaches the same
			answer out loud — "a machete that a teammate can body-block is a
			machete nobody swings in the doorway it exists for" — and adds every
			survivor to its ignore list. Guns and melee now agree about the same
			rule under the same flag instead of contradicting each other.

			No penetration is spent either way, exactly as a corpse costs none: a
			body that cannot be hurt should not be able to weaken the shot that
			passes through it.
		]]
		return not playersStopRounds()
	end
	return true
end

--[[
	Whether a "Debris" part is a prop a blast threw, rather than a corpse, a
	limb or the book. By where it is: inside the live map. DestructionService
	only ever throws the live map's own parts and never moves them out of it
	(blast searches the live root and nothing else, propRootOf keeps to it,
	stepFlights drops a flight that leaves it), and nothing else in the game
	puts a "Debris" part in the map: a corpse stays in Workspace.Infected, with
	whatever came off it, or is a player's own body, the book and the
	Tank's rock go to Workspace, a pipe bomb to ProjectileService's folder. The
	pieces a break throws are drawn by each client and never reach this.

	Asked only of the Debris group, which a round seldom meets.
]]
local function isThrownProp(part: BasePart): boolean
	local maps = Registry.find("MapService")
	if not maps or typeof(maps.getCurrentRoot) ~= "function" then
		return false
	end
	local root = maps:getCurrentRoot()
	return typeof(root) == "Instance" and part:IsDescendantOf(root)
end

--[[ The same for a gun whose rounds stay in a Tank or a Witch (boltStops), however far they would go:
     whoever stands behind one is not hit. ]]
local function isPierceableByBolt(result: RaycastResult): boolean
	local model = RigUtil.getCharacterFromPart(result.Instance)
	return not (model and RigUtil.stopsBolt(model)) and isPierceable(result)
end

--[[
	What a round passes through at no cost to its penetration, of the things
	isPierceable lets it through. A body that the round could not hurt, or
	the loose bits of one, costs nothing: the Gib and Ghost groups, the Debris
	group (a corpse, a severed limb, the enchantment book, a thrown pipe bomb,
	a survivor a Charger is carrying off), a dead body, and a teammate with
	friendly fire off. isPierceable's own comments promise exactly this, and
	RaycastUtil.pierce took a pierce for each of them anyway, so the Flare Gun
	(penetration 0) stopped dead on a gib or on the wave's book, and every
	other gun lost a body of reach to each corpse in front of it.

	Two things isPierceable lets through still cost a point:

	  a prop a blast threw (isThrownProp). It is in "Debris" only for the
	  Props.OwnershipSeconds after the blast, in the air or lying where it
	  fell, so a chair does not fling the survivors it meets,
	  and it is still scenery. Free, even the Flare Gun went on through it
	  (and, while pierce still filtered the nearest Model, through every wall
	  of the building it stood in), and a crate thrown across the room could
	  not be shot apart. The hit loop marks it and lets DestructionService
	  break it, as it always did.

	  a living player's body with friendly fire on, asked after the Gib and
	  Ghost groups and before Debris: the Charger carries its victim in
	  "Debris". A round that can hurt somebody pays to go through them, as for
	  a zombie. Free, the hit loop hurt the carried teammate and the round
	  went on into the Charger for nothing. A Versus ghost is its player's
	  Character for the whole infected half, the played body following it,
	  and nothing can hurt it in any mode, so the Ghost group stays free
	  first: an invisible box must never stop a round or cut its damage.

	Asked once, as pierce casts (isFreePass is the form it takes), and the
	answer rides on the hit as PierceHit.free. The shot's own damage can kill
	a zombie it paid to go through, and asked again afterwards, that zombie
	would read as a free corpse.
]]
local function passesFree(part: BasePart): boolean
	local group = part.CollisionGroup
	if group == "Gib" or group == "Ghost" then
		return true
	end
	if playersStopRounds() then
		local model, humanoid = RigUtil.getCharacterFromPart(part)
		if
			model
			and humanoid
			and humanoid.Health > 0
			and model:GetAttribute(Attributes.Infected.IsDead) ~= true
			and Players:GetPlayerFromCharacter(model)
		then
			return false
		end
	end
	if group == "Debris" then
		return not isThrownProp(part)
	end
	local model, humanoid = RigUtil.getCharacterFromPart(part)
	if not model or not humanoid then
		return false
	end
	if model:GetAttribute(Attributes.Infected.IsDead) == true or humanoid.Health <= 0 then
		return true
	end
	return Players:GetPlayerFromCharacter(model) ~= nil and not playersStopRounds()
end

local function isFreePass(result: RaycastResult): boolean
	return passesFree(result.Instance)
end

-- For what flies and is no bullet (FlameService): the same things are in nobody's way.
BallisticsService.passesFree = passesFree

--[[ The bodies the shooter's client says its shot met, each with where its root
     stood on that screen. A body is kept only when PositionHistory agrees it was
     there, and has one place however often it is claimed. ]]
type Sightings = { [Model]: { root: BasePart, where: Vector3 } }

-- For a line against one body and nothing else. See castPellet.
local bodyParams = RaycastUtil.including({})

local function readSightings(claimed: any, now: number, shooter: Model): Sightings?
	if not VALIDATION.LagCompensation or typeof(claimed) ~= "table" then
		return nil
	end
	local sightings: Sightings = {}
	for index = 1, VALIDATION.MaxSeenBodies do
		local claim = claimed[index]
		if typeof(claim) ~= "table" then
			break
		end
		local model, where = claim.model, claim.position
		-- Never the shooter's own body: it has a track too where players shoot each other.
		if typeof(model) ~= "Instance" or model == shooter or not isFiniteVector(where) then
			continue
		end
		local distance = PositionHistory.nearest(model :: Model, where, now)
		local root = PositionHistory.rootOf(model :: Model)
		if distance and root and distance <= VALIDATION.SeenTolerance and RigUtil.isAlive(model :: Model) then
			sightings[model :: Model] = { root = root, where = where }
		end
	end
	return if next(sightings) then sightings else nil
end

local function headPositionOf(character: Model): Vector3?
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	local root = RigUtil.getRoot(character)
	return if root then root.Position else nil
end

function BallisticsService:init()
	trove:add(Players.PlayerRemoving:Connect(function(player: Player)
		shooters[player] = nil
	end))
	-- Issued at join so the client has its base before its first shot.
	trove:add(Players.PlayerAdded:Connect(function(player: Player)
		stateFor(player)
	end))
	for _, player in Players:GetPlayers() do
		stateFor(player)
	end
end

function BallisticsService:start()
	trove:add(Remotes.Event.FireWeapon.OnServerEvent:Connect(function(player: Player, payload: any)
		if player.Parent ~= Players then
			return
		end
		--[[ Counted before anything can refuse the packet, because the client
		     counts every one it sends: a shot dropped for its fire rate still
		     used up its number on both sides. ]]
		local shooter = stateFor(player)
		shooter.shots += 1
		local seed = ShotPattern.seedFor(shooter.seedBase, shooter.shots)
		if typeof(payload) ~= "table" then
			return
		end
		--[[ A shot can land after the server has changed guns: the shooter's own
		     screen goes on firing the old one until the answer to the slot key
		     gets back to it. That shot belongs to the gun that was put away, so it
		     is dropped. Fired from the one now in hand, a held trigger and one
		     press of a slot key let the rocket launcher off by itself. ]]
		local inventory = Registry.find("InventoryService")
		if inventory and payload.weaponId ~= inventory:getActiveWeapon(player) then
			return
		end
		--[[ Every shot asked for, also those that are refused below for coming too soon: how many there are is
		     what tells a gun that has been made faster from a line that hung (Security/Habits). ]]
		if inventory then
			local _, asked = inventory:getActiveWeapon(player)
			if asked and asked.fireMode ~= "Melee" and not asked.nativeTool then
				Habits.hurry(
					player,
					"gun",
					WeaponConfig.getFireDelay(asked),
					payload.weaponId,
					asked.drawTime
				)
			end
		end
		if Habits.paused(player) then
			return
		end
		-- clientTime rides along in the payload and is ignored: what matters is
		-- not when the shot left but what the shooter was looking at, and `seen`
		-- says that outright. See PositionHistory.
		BallisticsService:resolveShot(player, payload.origin, payload.direction, seed, payload.seen)
	end))

	--[[ A refused shot leaves the ammo as it was. The shooter's screen has already taken
	     the round off, and with nothing to tell it otherwise it went on showing the gun
	     emptier than it was until some later shot was taken. ]]
	local tellAt = 0
	trove:add(RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < tellAt then
			return
		end
		tellAt = now + HEARD_INTERVAL
		for player, state in shooters do
			if state.told ~= state.shots then
				state.told = state.shots
				player:SetAttribute(Attributes.Player.ShotsHeard, state.shots)
			end
		end
	end))

	if VALIDATION.LagCompensation then
		trove:add(RunService.Heartbeat:Connect(function()
			local now = os.clock()
			if PositionHistory.isDue(now) then
				local infected = Registry.find("InfectedService")
				if infected then
					local bodies = infected:getAlive()
					--[[ And the players, where they shoot each other: a rival on the
					     run is as far behind on the shooter's screen as a zombie is.
					     A list of our own; the horde's is not ours to add to. ]]
					local survivors = if Rivals.isOn() then Registry.find("SurvivorService") else nil
					if survivors then
						bodies = table.clone(bodies)
						for _, body in survivors:getSurvivorCharacters() do
							table.insert(bodies, body)
						end
					end
					PositionHistory.sample(bodies, now)
				end
			end
		end))
	end

	--[[
		Aim state is tracked here because the cone depends on it and the cone is
		this service's to compute. Other services are free to connect to the same
		remote; Roblox delivers to every listener.
	]]
	trove:add(Remotes.Event.SetAimState.OnServerEvent:Connect(function(player: Player, isAiming: any)
		if typeof(isAiming) ~= "boolean" then
			return
		end
		stateFor(player).isAiming = isAiming
	end))
end

--[[ True while the player is aiming down sights, as the server understands it. ]]
function BallisticsService:isAiming(player: Player): boolean
	local state = shooters[player]
	return state ~= nil and state.isAiming
end

--[[ The cone the player's next shot would use, in degrees. For the crosshair's
     server-side twin, debug overlays and tests — resolveShot does not use it. ]]
function BallisticsService:getEffectiveSpread(player: Player): number
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return 0
	end

	local inventory = Registry.find("InventoryService")
	if not inventory then
		return 0
	end
	local _, definition = inventory:getActiveWeapon(player)
	if not definition then
		return 0
	end

	local state = stateFor(player)
	decayBloom(state, definition, os.clock())
	return coneFor(player, state, definition, character, humanoid)
end

--[[
	Resolves one trigger pull. Returns the hits, newest cast last, so a caller
	can read the shot without listening for anything.

	Every rejection returns an empty array and says nothing to the client. The
	client already drew its own tracer; it reconciles from the ammo attributes (once
	ShotsHeard says that this shot has been dealt with, whichever way) and the absence
	of a hitmarker, which is quieter and far harder to probe than an error would be.
]]
function BallisticsService:resolveShot(
	shooter: Player,
	origin: Vector3,
	direction: Vector3,
	seed: number,
	claimed: any?
): { Types.HitRecord }
	local records: { Types.HitRecord } = {}

	-- ── shape of the packet ──────────────────────────────────────────────────
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") then
		return records
	end
	if not isFiniteVector(origin) or not isFiniteVector(direction) then
		return records
	end
	if direction.Magnitude < EPSILON or direction.Magnitude > LONGEST_WAY then
		return records
	end
	if not isValidSeed(seed) then
		return records
	end

	-- ── is this player in a position to shoot at all ─────────────────────────
	local character = shooter.Character
	if not character or not character.Parent then
		return records
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return records
	end

	local now = os.clock()
	local state = stateFor(shooter)
	if not admitRate(state, now) then
		return records
	end

	local inventory = Registry.find("InventoryService")
	if not inventory then
		warnOnce("inventory", "InventoryService is not registered; every shot is being dropped")
		return records
	end

	local weaponId, definition = inventory:getActiveWeapon(shooter)
	if typeof(weaponId) ~= "string" or typeof(definition) ~= "table" then
		return records
	end
	if definition.fireMode == "Melee" then
		-- MeleeService owns the swing. A machete arriving on FireWeapon is a
		-- confused client, not an attack.
		return records
	end
	--[[
		── A NATIVE TOOL SPENDS A ROUND AND RESOLVES NOTHING ────────────────────
		The four Brickbattle weapons fire through their own Tool's remote, so
		resolving the shot here as well would be the same trigger pull twice —
		two sets of damage, two sounds, two impacts. That part is dropped.

		The AMMO is not. Their scripts carry no magazine, and a weapon in this
		game that never runs out is one the loadout cannot be balanced around, so
		the magazine is this game's: the count in the HUD is real, R reloads it,
		and an empty gun stops. The Tool still decides everything a shot DOES —
		what it spawns, what it sounds like, what it damages — which is the split
		this has had all along. This is the last line of it.

		The round is spent by NativeToolService, off the Tool's own Activated
		signal on the server, rather than here. That signal IS the weapon firing;
		a packet on this remote would only be the client claiming it did, and the
		client does not send one for these weapons at all — it activates the Tool
		instead. Consuming here would spend nothing and read as dead code.
	]]
	if definition.nativeTool then
		return records
	end

	--[[ Not from a turret seat, and outside the SurvivorService block so it
	     holds without it. Turret.lua fires the turret for whoever is manning
	     it; a client that skipped its own WeaponController check could send
	     FireWeapon as well and shoot its whole loadout at the same time. ]]
	if shooter:GetAttribute(Attributes.Player.ManningTurret) == true then
		return records
	end

	local survivors = Registry.find("SurvivorService")
	if survivors then
		if CANNOT_FIRE_STATES[survivors:getState(shooter)] then
			return records
		end
		-- Down means the pistol, and only the pistol. Firing a rifle from the
		-- floor would remove the entire cost of going down.
		if shooter:GetAttribute(Attributes.Player.IsWalrus) == true then
			-- See MeleeService for the note; the ability is a trade, not a second
			-- set of guns.
			return records
		end
		if survivors:isIncapacitated(shooter) and not WeaponConfig.firesWhileDowned(definition) then
			return records
		end
	end

	--[[ The gun's own rpm (FIRE_EARLY). Kept per gun, so swapping to another one
	     neither waits for the first one's pump nor starts that pump's clock
	     again. ]]
	local due = state.dueAt[weaponId] or 0
	if now < due - FIRE_EARLY then
		return records
	end

	-- ── is the shot coming from where the shooter says it is ─────────────────
	local headPosition = headPositionOf(character)
	if not headPosition then
		return records
	end
	-- (Taken or not: one that comes from further off than a camera stands is looked at again when the body has caught up.)
	Habits.shotFrom(shooter, origin, headPosition, RigUtil.getRoot(character))
	if (origin - headPosition).Magnitude > VALIDATION.PositionTolerance then
		return records
	end
	if
		VALIDATION.RequireLineOfSight
		and not RaycastUtil.hasLineOfSight(headPosition, origin, { character })
	then
		-- Within tolerance but through a wall: the muzzle has been pushed into
		-- the room next door.
		return records
	end

	-- Ammo is InventoryService's, always. It is also the last check, so a shot
	-- rejected for any other reason costs the player nothing.
	if not inventory:consumeAmmo(shooter, 1) then
		return records
	end

	-- ── the cone ─────────────────────────────────────────────────────────────
	local unit = direction.Unit
	decayBloom(state, definition, now)
	local spread = coneFor(shooter, state, definition, character, humanoid)
	state.bloom = math.min(state.bloom + definition.bloomPerShot, math.max(definition.spreadMax, 0))
	state.dueAt[weaponId] = math.max(due, now) + WeaponConfig.getFireDelay(definition)

	--[[
		Told to everyone else before a single ray is cast. Remote muzzle flash and
		gunfire are how a player knows a teammate is engaging something, and the
		couple of milliseconds the resolution takes is time that feedback does not
		need to spend waiting. `spread` rides along so a remote client can rebuild
		the identical cone from the seed.
	]]
	Remotes.fireAllExcept("WeaponFired", shooter, {
		shooter = shooter,
		weaponId = weaponId,
		origin = origin,
		direction = unit,
		seed = seed,
		spread = spread,
	})

	--[[ Everyone but the shooter, for the same reason the WeaponFired remote
	     above them excludes the shooter: they have already had it. The client
	     plays its own gunshot flat and immediate on the frame the trigger goes
	     down, so a world emitter at the muzzle reached them a round trip later
	     as a slapback echo of their own gun — on every shot, all game.

	     The cost is bounded and was designed for exactly this call. _playExcluding
	     gathers listeners inside the definition's own rolloff and nobody else, so
	     a four-player team spread across a map is usually one or two messages
	     rather than three; it admits ONCE against the category budget however
	     many it sends; and it picks the id and the pitch once, so the team hears
	     one gunshot from one gun rather than a chord. ]]
	local audio = Registry.find("AudioService")
	if audio then
		audio:playAt(ShotSound.of(weaponId, definition.quiet), origin, nil, shooter)
	end

	--[[ After the remote and the sound, before the rays. Everything a listener
	     does with this is presentation on somebody else's screen, and none of it
	     should sit in front of the resolution the shot is actually for. ]]
	BallisticsService.fired:fire(shooter, weaponId, definition)

	-- ── resolution ───────────────────────────────────────────────────────────

	--[[
		A round that FLIES resolves nothing here.

		Everything above this line still happened — the shooter was validated, the
		ammunition was spent, the other clients were told and the report played —
		because all of that is about pulling the trigger and none of it is about
		where the shot lands. What is skipped is the part that assumes the shot has
		ALREADY landed: the pellet rays, the tracer, the impact, and the blast at
		the end of the ray.

		A travelling round decides all four for itself, later, wherever it gets to.
		Casting a ray as well would blow a hole in whatever is in front of the
		shooter at the instant they fired AND send a rocket at it — the weapon
		would hit twice, once instantly.

		Returns no records on purpose. There is no hit yet to report, and inventing
		one would put a hitmarker on a shot still in the air.
	]]
	--[[
		And the paint, for the one gun that has any.

		Taken from the SEED rather than rolled here, which is what makes one
		trigger pull one colour everywhere: the shooter's own tracer is drawn on
		their machine from the same seed before this code has run at all, and a
		colour rolled on the server would have meant a green streak followed by a
		pink splat. See WeaponConfig.paintColor.

		Nil for all thirty-five other guns, and the pellet loop tests it before it
		tests anything else, so paint costs a nil check on every other shot in
		the game. See PaintService.

		ABOVE the travelling-round branch, not below it, because the paintball is
		now on both sides of that line: its colour has to reach the round it
		launches as well as the splat a hitscan shot leaves. It was below, which
		meant the one gun this exists for could not see it.
	]]
	local paintColor = WeaponConfig.paintColor(definition, seed)
	local paint: any = if paintColor then Registry.find("PaintService") else nil

	-- A flame flies as well, and what it does when it gets there is not a round's business.
	if definition.projectile and definition.flame then
		local flames = Registry.find("FlameService")
		if flames then
			flames:toss(shooter, weaponId, definition, origin, unit, character)
		else
			warnOnce("flames", "FlameService is missing; the Lamplighter fires nothing at all")
		end
		return records
	end

	if definition.projectile then
		local projectiles = Registry.find("ProjectileService")
		if projectiles and typeof(projectiles.launch) == "function" then
			--[[
				A round that goes off, or a round that lands.

				The condition used to require a blast, which quietly meant a
				travelling round could only ever be a rocket: give the classic
				paintball a ProjectileProfile and no blastRadius and it fell
				straight through to the hitscan path below, resolving at the
				trigger while carrying a description of a ball in flight.

				`contact` is what the other half needs — the single-target damage,
				the paint profile and this shot's colour. Nil for a launcher, which
				re-finds its targets in a radius and paints nothing.
			]]
			local contact: any = nil
			if not (definition.blastRadius and definition.blastDamage) then
				contact = {
					definition = definition,
					damage = definition.damage,
					paint = definition.paint,
					tint = paintColor,
					--[[ The same two numbers the hitscan path below reads, handed
					     to a round that has to spend them over a flight instead of
					     along a ray. Absent for a weapon that pierces nothing,
					     which is every one of them but the classic slingshot.

					     `left` is mutable and per shot, which is why this table is
					     built here rather than shared: two pellets in the air at
					     once must not share a counter. ]]
					pierce = if definition.penetration > 1
						then {
							left = definition.penetration - 1,
							-- How many it has been through, for the damage context.
							spent = 0,
							falloff = definition.penetrationFalloff,
							--[[ PelletScript gives up under one point of damage.
							     The same floor, so the chain ends where the
							     original's does rather than at an arbitrary
							     depth. ]]
							floor = 1,
						}
						else nil,
				}
			end
			projectiles:launch(
				shooter,
				weaponId,
				origin,
				unit,
				definition.projectile,
				definition.blastRadius or 0,
				definition.blastDamage or 0,
				character,
				contact
			)
		else
			--[[ Loud, because the alternative is silent. A hitscan weapon with no
			     ProjectileService still fires and simply does not explode; this one
			     fires NOTHING, and a player whose launcher does nothing at all has
			     no way to tell that from a bug in their own aim. ]]
			warnOnce(
				"projectile",
				"ProjectileService:launch is missing; travelling-round weapons fire nothing at all"
			)
		end
		return records
	end

	local damageService = Registry.get("DamageService")
	local damageType = if definition.pellets > 1 then Enums.DamageType.Pellet else Enums.DamageType.Bullet
	local maxDistance = definition.maxRange * VALIDATION.MaxRangeSlack
	local directions = ShotPattern.generate(unit, seed, definition.pellets, spread)
	local ignore: { Instance } = { character }
	--[[ With friendly fire off, teammates are left out of the cast altogether,
	     as MeleeService does. passesFree would let the round through them for
	     nothing now, but a body the cast never meets is cheaper still: no ray
	     stops on it, a crowded doorway spends none of RaycastUtil's
	     MAX_FREE_PASSES, and the hit loop has nothing to skip. Before free
	     passes this list was all that did it, and a teammate in a doorway
	     halved an M1911A1's damage to the zombie behind them, used up its
	     second body, and stopped a no-penetration round such as the flare
	     gun's dead in their back. ]]
	if survivors and not playersStopRounds() then
		for _, other in survivors:getSurvivorCharacters() do
			if other ~= character then
				table.insert(ignore, other)
			end
		end
	end

	local tracersSent = 0
	local impactsSent = 0
	-- The last thing the shot met, for a gun that leaves something burning there.
	local rest: RaycastUtil.PierceHit? = nil

	--[[ Where the shot landed, for the pogo below. Taken from the first pellet
	     only: a volley is one trigger pull and must be one launch. ]]
	local pogoAt: Vector3? = nil
	local pogoHit = false

	--[[
		The world's half of a pellet: a window it shatters, a crate it splinters.

		Found once per SHOT rather than once per pellet, and guarded the way paint
		and pogo are: a missing DestructionService costs the broken glass and never
		the shot. For the scenery nearly every pellet lands on, its `hit` is one
		table read that answers false, so the loop below allocates nothing more than
		it did before it was asked.
	]]
	local destruction: any = Registry.find("DestructionService")
	if destruction and typeof(destruction.hit) ~= "function" then
		destruction = nil
	end
	--[[ Except for a launcher, whose round is its blast's business rather than a
	     bullet's. The explosion at the end of this ray breaks whatever it landed
	     on — AFTER DamageService has let that window shield whoever stood behind
	     it, which is exactly what the travelling rockets in ProjectileService
	     do. A bullet's hit as well would break the pane first and let the same
	     rocket's blast straight through it. ]]
	if destruction and definition.blastRadius and definition.blastDamage then
		destruction = nil
	end

	--[[ One trigger pull of a multi-pellet weapon is one shot to the gore roll: a
	     body the blast kills is rolled once every pellet has landed, with all of
	     the blast that went into it rather than the killing pellet's sliver. See
	     the note on a shotgun blast in DamageService. A single round has nothing
	     to add up and carries no tally. ]]
	local shot = if definition.pellets > 1 then damageService:newShot() else nil

	local sightings = readSightings(claimed, now, character)
	local unseen = ignore
	if sightings then
		unseen = table.clone(ignore)
		for model in sightings do
			table.insert(unseen, model)
		end
	end

	-- What this gun's rounds go on through.
	local through: (RaycastResult) -> boolean = isPierceable
	if definition.boltStops then
		through = isPierceableByBolt
	end

	--[[
		── WHAT THE SHOOTER SAW ───────────────────────────────────────────────────
		The bodies in `sightings` are judged where the shooter saw them, before
		anything else and only once. The pellet's own line is moved over by as far
		as the body has gone since, and where it meets the body then is the spot
		this pellet hit on the shooter's screen. The nearest such body is the one
		the pellet was for, and it is cast from the shooter's eye at that same spot,
		where the body is NOW, through whatever is in the way now: a zombie that has
		got behind something since is behind it, and a pellet that went past its
		shoulder goes past its shoulder.

		First, because an ordinary cast gives the shot to whoever has run into the
		line meanwhile. In a big crowd on the move that was two shots in three, and
		the zombie in the crosshair ran on. Once, because a body tested in both places
		has two chances to be hit, and a shotgun put up to a third more pellets
		into a runner than into one standing still. So the ordinary cast, which
		every other pellet gets, leaves these bodies out (`unseen`).
	]]
	local function castPellet(pelletDirection: Vector3): ({ RaycastUtil.PierceHit }, Vector3)
		local reach = maxDistance
		local spot: Vector3? = nil
		if sightings then
			for model, sighting in sightings do
				bodyParams.FilterDescendantsInstances = { model }
				local gone = sighting.root.Position - sighting.where
				local met, far = RaycastUtil.firstMet(origin + gone, pelletDirection * reach, bodyParams)
				if met then
					-- From here on, only a body nearer than this one matters.
					reach = far
					spot = met.Position
				end
			end
		end
		if spot and (spot - origin).Magnitude > EPSILON then
			local again = (spot - origin).Unit
			local found = RaycastUtil.pierce(
				origin,
				again,
				maxDistance,
				definition.penetration,
				ignore,
				through,
				isFreePass
			)
			--[[ Any infected will do, or any rival: the round meets whoever is in front of that
			     body now. A body an earlier pellet of this same blast has killed
			     counts too, or the gore roll would hear about the killing pellet
			     and no other, and the zombie would fall over in one piece (see
			     DamageService's note on a shotgun blast). ]]
			for _, hit in found do
				local model = hit.model
				if
					model
					and (RigUtil.isInfected(model) or (Rivals.isOn() and RigUtil.isSurvivor(model)))
					and (RigUtil.isAlive(model) or (shot and damageService:shotKilled(shot, model)))
				then
					return found, again
				end
			end
		end
		local hits = RaycastUtil.pierce(
			origin,
			pelletDirection,
			maxDistance,
			definition.penetration,
			unseen,
			through,
			isFreePass
		)
		return hits, pelletDirection
	end

	-- How every pellet's hit is applied. One closure per shot, not per pellet.
	local function pelletContext(
		hit: RaycastUtil.PierceHit,
		region: string,
		pelletDirection: Vector3,
		pierced: number
	): Types.DamageContext
		return Types.newDamageContext({
			attacker = shooter,
			weaponId = weaponId,
			-- The gun as it was fired, with what is on it (DamageService, falloff).
			definition = definition,
			damageType = damageType,
			region = region,
			hitPart = hit.instance,
			hitPosition = hit.position,
			hitNormal = hit.normal,
			direction = pelletDirection,
			distance = hit.distance,
			piercedCount = pierced,
			shot = shot,
			-- Which trigger pull this was: whoever pulled it has drawn it already. See below.
			seed = seed,
		})
	end

	for _, pelletDirection in directions do
		local hits: { RaycastUtil.PierceHit }
		hits, pelletDirection = castPellet(pelletDirection)

		local last = hits[#hits]
		local endPosition = if last then last.position else origin + pelletDirection * maxDistance
		local piercedBodies = 0
		-- What this pellet still carries, and whether it has been through a window
		-- yet. Both only ever change on the rare pellet that breaks one.
		local pelletDamage = definition.damage
		local throughGlass = false

		if pogoAt == nil then
			pogoAt = endPosition
			--[[ Whether anything was actually struck, kept apart from where the
			     ray ended. They differ on a miss, where endPosition is simply the
			     far end of the ray — and a pogo off thin air is the exact bug the
			     standalone pack shipped. See PogoService. ]]
			pogoHit = last ~= nil
		end

		--[[ Once round for an ordinary pellet. A second time only when the first
		     pass broke a window this pellet is allowed to carry on through — see
		     THROUGH THE WINDOW below. ]]
		while true do
			local pane: RaycastUtil.PierceHit? = nil

			for _, hit in hits do
				local model, targetHumanoid = RigUtil.getCharacterFromPart(hit.instance)

				if model and targetHumanoid and RigUtil.isAlive(model) then
					--[[ A living body the round went through for nothing
					     (hit.free, see passesFree) is one it could not hurt.
					     With friendly fire off it is not shot at all: it is a
					     teammate or a Versus ghost, and DamageService would
					     only refuse the hit and tell the shooter off for it.
					     And it never counts toward the falloff: a played
					     infected's ghost box sits round its legs, so a leg shot
					     could meet the ghost first and lose up to half its
					     damage to a body nobody can see. ]]
					if not hit.free or playersStopRounds() then
						local region = RigUtil.getHitRegion(hit.instance)
						local result = damageService:applyDamage(
							model,
							pelletDamage,
							pelletContext(hit, region, pelletDirection, piercedBodies)
						)

						if not result.blocked then
							table.insert(records, {
								model = model,
								part = hit.instance,
								position = hit.position,
								normal = hit.normal,
								distance = hit.distance,
								region = region,
								result = result,
							})
						end
					end

					if not hit.free then
						piercedBodies += 1
					end
				elseif model and targetHumanoid and shot and damageService:shotKilled(shot, model) then
					--[[ A body an earlier pellet of this same blast has killed. The
					     round goes on through it for nothing, as through any corpse,
					     and it hurts nobody; but what it would have done still goes
					     into that body's gore roll, so a point-blank blast is judged
					     as the blast it was. DamageService works the number out by
					     the ordinary arithmetic and writes nothing. ]]
					damageService:applyDamage(
						model,
						pelletDamage,
						pelletContext(hit, RigUtil.getHitRegion(hit.instance), pelletDirection, piercedBodies)
					)
				elseif not model and not hit.free then
					-- Scenery. Blood on flesh is GoreService's; sparks and dust on the
					-- world are this one's. A free pass (a gib, the book) is not
					-- scenery: the round went through it, so it leaves no mark on it.
					-- A prop a blast threw is (passesFree): it is marked, and
					-- DestructionService may still break it.

					--[[ Whether it broke, asked FIRST: something that just broke has
					     no surface left to mark. The WorldBroken event is this
					     pellet's effect and the break sound is its noise, and an
					     impact sent as well would leave a bullet hole and a paint
					     splat hanging in the empty window. ]]
					local broke, wasPane = false, false
					if destruction then
						broke, wasPane = destruction:hit(
							hit.instance,
							hit.position,
							pelletDirection,
							pelletDamage,
							"Bullet"
						)
					end

					if broke then
						-- Scenery ends a pierce, so a pane that broke is this pass's last hit.
						if wasPane and not throughGlass then
							pane = hit
						end
					else
						--[[ And paint, for the gun that leaves some. Applied before the
						     impact event so the answer can ride along on it: PaintService
						     returns the colour it actually put down, or nil when the shot
						     landed on something it refuses to recolour — a puzzle prop, a
						     barricade, a wall too big to be a prop — and the client then
						     draws a splat only where a real one went. A splat on a
						     surface that did not change colour is the gun looking broken
						     in exactly the places it is being careful. ]]
						local splat: Color3? = nil
						if paintColor and paint and typeof(paint.splash) == "function" then
							splat = paint:splash(hit.instance, paintColor, definition.paint)
						end

						if impactsSent < MAX_IMPACT_EVENTS_PER_SHOT then
							impactsSent += 1
							Remotes.fireInRange("ImpactEffect", hit.position, EFFECT_RADIUS, {
								position = hit.position,
								normal = hit.normal,
								material = hit.material,
								damageType = damageType,
								paint = splat,
								--[[ Whose round it was, and which. The shooter's own screen had
								     the sparks, the hole and the sound on the frame of the press
								     (Effects/HitFeel), and leaves these out by that. A round it
								     had drawn nothing for still shows. ]]
								shooter = shooter.UserId,
								shot = seed,
							})
						end
						if audio then
							-- Not to the shooter: theirs comes with the sparks, see above.
							audio:playAt(
								AudioConfig.Impact[MATERIAL_SOUND[hit.material] or DEFAULT_MATERIAL_SOUND],
								hit.position,
								nil,
								shooter
							)
						end
					end
				end
			end

			if not pane then
				break
			end

			--[[
				── THROUGH THE WINDOW ─────────────────────────────────────────────
				A window that breaks does not stop the round that broke it: the zombie
				behind it takes the shot at DestructionConfig.Glass.PierceDamageScale.
				Once per pellet, so a glass arcade still ends a shot eventually.

				NOT by letting isPierceable pass glass. Whether a pane lets the round
				on is whether THIS pellet breaks it, and that is settled in the loop
				above, after the cast: a pane that holds stops a round like any wall.
				(It was also how to lose a whole building: pierce used to filter out
				the nearest ancestor MODEL of whatever it went through, and for a
				window that is the building.) Instead a second pierce starts just
				past the pane. The pane itself needs no filtering: broken, it has
				left every query this cast makes (DestructionService).

				The second cast starts with the filter the first one had built: the
				bodies and parts it already went through, which a body straddling the
				frame would otherwise take the same pellet twice from. Its budget is
				what was left, and its distances are counted from the muzzle, because
				range falloff reads them. Everything here allocates, and runs only on
				a pellet that just broke a window.
			]]
			throughGlass = true
			pelletDamage *= DestructionConfig.Glass.PierceDamageScale

			local skip = table.clone(ignore)
			--[[ What the first pass really spent, as pierce decided it while it
			     cast (PierceHit.free): a free pass cost nothing and everything
			     else a point, the passes past RaycastUtil's MAX_FREE_PASSES
			     included. Never asked again here. The loop above has just dealt
			     this pellet's damage, and a zombie it killed would read as a free
			     corpse and hand its point back. ]]
			local spent = 0
			for index = 1, #hits - 1 do
				local earlier = hits[index]
				table.insert(skip, if earlier.model then earlier.model else earlier.instance)
				if not earlier.free then
					spent += 1
				end
			end
			local stepped = pane.distance + 0.1
			local resumed = RaycastUtil.pierce(
				pane.position + pelletDirection * 0.1,
				pelletDirection,
				maxDistance - stepped,
				math.max(definition.penetration - spent, 0),
				skip,
				through,
				isFreePass
			)
			for _, later in resumed do
				later.distance += stepped
			end

			hits = resumed
			last = hits[#hits]
			endPosition = if last then last.position else origin + pelletDirection * maxDistance
		end

		if definition.flame and last and not last.free then
			rest = last
		end

		if tracersSent < MAX_TRACER_EVENTS_PER_SHOT then
			tracersSent += 1
			-- Ranged along the whole beam: a tracer that crosses a room is worth
			-- drawing to a client standing anywhere near it, either end included.
			Remotes.fireNearSegment("TracerEffect", origin, endPosition, EFFECT_RADIUS, {
				origin = origin,
				endPosition = endPosition,
				weaponId = weaponId,
				-- Who fired, so the shooter's own client can skip the echo of
				-- a tracer it already drew without guessing from where it began.
				shooter = shooter.UserId,
				--[[ Nil for every gun but the paintball. The shooter never sees
				     this one — their own tracer was drawn locally from the same
				     seed, and is already this colour — so it is here for the rest
				     of the team, who would otherwise watch a green streak land as
				     a pink splat. ]]
				tint = paintColor,
			})
		end

		--[[
			A blast weapon detonates where its shot lands.

			After the pellet's own damage, not instead of it: a rocket that hits a
			Tank in the chest does its direct hit AND its explosion, which is the
			difference between a good shot and a panicked one. `endPosition` is
			already the right point — the last thing the pierce hit, or the end of
			the ray if it hit nothing, which is a rocket sailing past and going off
			on the wall behind.

			Inside the pellet loop rather than after it, so a hypothetical
			multi-pellet launcher would explode once per pellet rather than once
			for the volley. Nothing in the roster does that today; the alternative
			reads as if it could not.

			ProjectileService owns explosions — the camera falloff, the atmosphere
			flash and the gib rule are what make one read as an explosion, and they
			are not per-weapon decisions. Absent, the shot is simply a bullet: this
			must never be the reason a round fails to fire.
		]]
		if definition.blastRadius and definition.blastDamage then
			local projectiles = Registry.find("ProjectileService")
			if projectiles and typeof(projectiles.detonate) == "function" then
				projectiles:detonate(
					shooter,
					endPosition,
					definition.blastRadius,
					definition.blastDamage,
					weaponId
				)
			end
		end
	end

	--[[ What is left of the shot goes on burning where it ended (the flare gun). It does nothing to
	     anybody that the shot has not done already. ]]
	if definition.flame and rest then
		local flames = Registry.find("FlameService")
		if flames then
			flames:leave(shooter, weaponId, definition, rest.position, rest.normal, rest.instance)
		end
	end

	--[[ Every pellet has landed, so each body the blast killed gets its gore roll
	     now, with the whole blast counted. DamageService defers a settle of its
	     own as well, so this line going missing would cost a frame, not a body. ]]
	if shot then
		damageService:settleShot(shot)
	end

	--[[
		And the pogo, for the two weapons that have one.

		OUTSIDE the pellet loop, unlike the blast above it, and the difference is
		deliberate: a blast per pellet is a hypothetical multi-pellet launcher
		exploding once per pellet, which is arguably right. A launch per pellet
		is a shotgun-shaped pogo weapon throwing its user into orbit for one
		trigger pull, which is not.

		Guarded like the blast is. Absent, the shot is simply a bullet — this must
		never be the reason a round fails to fire.
	]]
	if definition.pogo and pogoAt then
		local pogo = Registry.find("PogoService")
		if pogo and typeof(pogo.launch) == "function" then
			pogo:launch(shooter, definition.pogo, pogoAt, pogoHit)
		end
	end

	BallisticsService.resolved:fire(shooter, #records > 0)
	return records
end

Registry.register("BallisticsService", BallisticsService)

return BallisticsService
