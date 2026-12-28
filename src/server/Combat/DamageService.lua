--!strict
--[[
	DamageService — the one place health changes.

	Every bullet, pellet, claw, explosion and fire tick in Fading Light ends up
	here. Nothing else in the codebase may touch Humanoid.Health, and the reason
	is not tidiness: the headshot rule, friendly fire, penetration falloff and the
	gore roll all have to agree on the same arithmetic, and eight subsystems only
	agree on arithmetic when exactly one of them does it.

	The order of operations below is the contract from docs/ARCHITECTURE.md and it
	is load-bearing. Region multiplier BEFORE falloff BEFORE resistance means a
	distant headshot still reads as a headshot; applying resistance first would
	let a boss eat the head's 2.5x and make aiming pointless against exactly the
	enemy you most need to aim at.

	── headshotAlwaysKills ─────────────────────────────────────────────────────
	A head hit on an infected whose definition sets the flag is lethal, whatever
	the gun. Nobody has it today: with it on the Commons every gun killed every one
	of them with one bullet, and which gun it was did not matter. The step stays for
	a creature that is meant to have one weak spot and nothing else.

	It is applied by RAISING the damage to exactly the target's remaining health,
	never to infinity. Overkill drives the gore roll, so a pistol tap that pops a
	head must not produce the same explosion of meat as a point-blank shotgun
	blast. A hit whose honest arithmetic already exceeds the target's health keeps
	its real number and its real overkill.

	── what this service deliberately does NOT do ──────────────────────────────
	It never ragdolls, gibs, incapacitates or despawns anything itself. It decides
	how much damage landed and hands the outcome to the service that owns the
	body: SurvivorService, InfectedService, GoreService. A survivor corpse in
	particular stays SurvivorService's property because it is still a defib
	target — gibbing a downed teammate would delete a revive.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local EveryManConfig = require(Shared.Config.EveryManConfig)
local GameConfig = require(Shared.Config.GameConfig)
local GoreConfig = require(Shared.Config.GoreConfig)
local HitFeelConfig = require(Shared.Config.HitFeelConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RequisitionConfig = require(Shared.Config.RequisitionConfig)
local RigUtil = require(Shared.Util.RigUtil)
local Rivals = require(Shared.Util.Rivals)
local SettingsConfig = require(Shared.Config.SettingsConfig)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local WeaponConfig = require(Shared.Config.WeaponConfig)

type DamageContext = Types.DamageContext
type DamageResult = Types.DamageResult

local DamageService = {}

--[[ Fired after every application that actually moved a health bar.
     (target: Model, result: DamageResult, ctx: DamageContext) ]]
DamageService.damageDealt = Signal.new()

-- Difficulty is a Director-owned string that changes at most once a round.
-- Re-asking for it once per pellet of a ten-pellet blast is pure overhead.
local DIFFICULTY_CACHE_TIME = 2.0

-- Blood scale handed to GoreService for a hit that did NOT kill, normalised
-- against max health so chipping a Tank does not spray like a gibbed Common.
local MIN_BLOOD_SCALE = 0.2

-- An explosion samples two points per target. A survivor crouched behind a low
-- crate is exposed from the head and covered at the root; either sightline
-- counts, because "I was clearly behind the wall and still died" is the worst
-- possible read on a grenade.
local EXPLOSION_HEAD_OFFSET = Vector3.new(0, 2, 0)

local EPSILON = 1e-4

local warned: { [string]: boolean } = {}
local cachedDifficulty: any = nil
local cachedDifficultyAt = 0

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[DamageService] " .. message)
end

--[[ What somebody trying out how strong the guns ought to be has set them to (Round/TestSwitches, Guns).
     Asked in Studio only. ]]
local IN_STUDIO = RunService:IsStudio()
local function gunShare(): number
	local switches = Registry.find("TestSwitches")
	return if switches and typeof(switches.gunShare) == "function" then switches.gunShare() else 1
end

local function isFiniteNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

--[[
	The Director owns difficulty; DirectorConfig owns what each difficulty means.
	Read through an optional getter so damage still resolves before the Director
	boots, and so a game with no Director at all plays exactly like Normal (whose
	multipliers are 1.0 and 0.25 — identical to the GameConfig defaults).
]]
local function difficultyProfile(): any
	local now = os.clock()
	if cachedDifficulty and now - cachedDifficultyAt < DIFFICULTY_CACHE_TIME then
		return cachedDifficulty
	end

	local profile = DirectorConfig.Difficulty[DirectorConfig.DefaultDifficulty]
	local director = Registry.find("DirectorService")
	if director and typeof(director.getDifficulty) == "function" then
		local ok, name = pcall(director.getDifficulty, director)
		if ok and typeof(name) == "string" and DirectorConfig.Difficulty[name] then
			profile = DirectorConfig.Difficulty[name]
		end
	end

	cachedDifficulty = profile
	cachedDifficultyAt = now
	return profile
end

--[[ Where the damage came from, for the victim's directional hit indicator.
     Falls back to walking back up the shot line, which is exact for anything
     hitscan and still points at the right half of the room for everything else. ]]
local function sourcePositionFor(ctx: DamageContext): Vector3
	--[[ First, because it is the only field that means "this damage came from a
	     PLACE". Everything below answers "who did it", and for a fire or a blast
	     those are different questions with different answers — see the field's
	     note in Shared/Types. ]]
	if ctx.sourcePosition then
		return ctx.sourcePosition
	end
	if ctx.attackerModel then
		local root = RigUtil.getRoot(ctx.attackerModel)
		if root then
			return root.Position
		end
	end

	local attacker = ctx.attacker
	local character = attacker and attacker.Character
	if character then
		local root = RigUtil.getRoot(character)
		if root then
			return root.Position
		end
	end

	if ctx.direction.Magnitude > EPSILON and ctx.distance > 0 then
		return ctx.hitPosition - ctx.direction.Unit * ctx.distance
	end
	return ctx.hitPosition
end

--[[
	SurvivorService and InfectedService both return a DamageResult. This makes
	sure that whatever comes back is usable even while those services are still
	being written: a missing or malformed result is rebuilt from the humanoid's
	observed health delta, which is the truth regardless of what was reported.

	`humanoidIsAuthoritative` is true only for infected. A survivor's real health
	lives in SurvivorService's incap model, so their Humanoid is a presentation
	detail and must never be read as a verdict on whether they died.
]]
local function coerceResult(
	raw: any,
	healthBefore: number,
	humanoid: Humanoid,
	requested: number,
	humanoidIsAuthoritative: boolean
): DamageResult
	local health = math.max(humanoid.Health, 0)

	if typeof(raw) == "table" and isFiniteNumber(raw.dealt) then
		raw.blocked = raw.blocked == true
		-- An infected at zero health is dead whatever the caller reported.
		-- Without this, a service that forgets to set `killed` silently costs the
		-- kill its gore, its hitmarker and the Director's relief. Survivors are
		-- exempt: their health lives in SurvivorService's incap model, not in the
		-- Humanoid, so a downed teammate at zero is not a corpse.
		raw.killed = raw.killed == true or (humanoidIsAuthoritative and health <= 0)
		if not isFiniteNumber(raw.overkill) then
			raw.overkill = math.max(requested - healthBefore, 0)
		end
		if typeof(raw.goreLevel) ~= "string" then
			raw.goreLevel = Enums.GoreLevel.None
		end
		if not isFiniteNumber(raw.remainingHealth) then
			raw.remainingHealth = health
		end
		return raw
	end

	local dealt = math.max(healthBefore - health, 0)
	return {
		dealt = dealt,
		blocked = dealt <= 0 and health > 0,
		killed = humanoidIsAuthoritative and health <= 0,
		overkill = math.max(requested - healthBefore, 0),
		goreLevel = Enums.GoreLevel.None,
		severedPart = nil,
		remainingHealth = health,
	}
end

--[[
	The kill feed, for infected kills only — SurvivorService already owns the
	survivor-death line.

	It has to be throttled, and the throttle is categorical rather than a token
	bucket, because during a wave the feed's problem is not volume per second but
	relevance: forty-six commons die in the time it takes to read one line, and a
	feed that scrolls the whole horde is a feed nobody looks at.

	  * a SPECIAL or a BOSS dying is news the whole team wants — broadcast it
	  * a Common dying is not news. It goes back to the player who killed it and
	    to nobody else, only on a headshot, and only every HEADSHOT_STREAK_STEP
	    of them in a row — so the line reads as "you are stringing headshots
	    together", which is the only thing about a common kill worth a row.

	A single miss (any non-headshot kill) resets the count, which is what makes
	the line mean something.
]]
local HEADSHOT_STREAK_STEP = 5

-- Weak keys: a player who leaves is collected with their streak, so this needs
-- no PlayerRemoving connection and this service needs no lifecycle at all.
local headshotStreaks: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

--[[
	Tells a shooter, once, that they are hitting a teammate.

	Throttled per player rather than per shot: an automatic weapon into a
	teammate's back would otherwise be fifteen identical notices a second, which
	is not a warning, it is a fault. One message, then silence for long enough
	that a second incident later still says something.

	The table is weak-keyed so a player who leaves takes their entry with them
	rather than pinning the Player instance for the life of the server.
]]
local lastFriendlyWarnAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function warnFriendlyFire(attacker: Player?, damageType: string?)
	if not attacker or not attacker.Parent then
		return
	end
	--[[ Never for a melee swing. Swinging a machete in a doorway full of
	     teammates is the correct panic response and always has been — it is
	     zeroed rather than reduced for exactly that reason — so telling the
	     player off for it would be teaching them the wrong lesson with the wrong
	     words. ]]
	if damageType == Enums.DamageType.Melee then
		return
	end
	--[[ And never for a HAZARD, which is a different mistake or none at all.

	     "DON'T SHOOT TEAM MATES" is about a shot you aimed. A fire pool re-tests
	     every body in it four times a second for its whole life, naming the
	     thrower as the attacker, so a teammate who walks into a molotov that was
	     already burning made the thrower shout at themselves on a loop — for a
	     place they chose before that teammate was standing in it. An airstrike is
	     the same shape.

	     The words are also simply wrong for both: nobody shot anybody. Until
	     there is a message that fits a hazard, silence beats the wrong sentence
	     on a four-second timer. ]]
	if damageType == Enums.DamageType.Fire or damageType == Enums.DamageType.Explosive then
		return
	end
	local now = os.clock()
	local last = lastFriendlyWarnAt[attacker]
	if last and now - last < GameConfig.Survivor.FriendlyFireWarnCooldown then
		return
	end
	lastFriendlyWarnAt[attacker] = now
	Remotes.Event.Notice:FireClient(attacker, { text = "DON'T SHOOT TEAM MATES", tone = "Warn" })
end

--[[
	How much of the infected's damage one player has asked to receive.

	1.0 for anybody who never touched the setting, which is everybody by default.
	The value is read back through SettingsConfig rather than trusted as written,
	because an attribute is a public surface: a future tool, a plugin or a
	mistake elsewhere could put anything on it, and every path out of that table
	is at most 1.
]]
local function personalDamageScale(player: Player?): number
	if not player then
		return 1
	end
	local choice = player:GetAttribute(Attributes.Player.Difficulty)
	if typeof(choice) ~= "string" then
		return 1
	end
	local profile = SettingsConfig.Difficulty[choice]
	if not profile or not isFiniteNumber(profile.incomingDamage) then
		return 1
	end
	return math.clamp(profile.incomingDamage, 0, 1)
end

--[[
	What a hit does to a rival, in EVERY MAN FOR THEMSELVES: the table in EveryManConfig,
	and never the gun's damage to zombies. `reach` is what the distance and the bodies it
	went through have left of it. `definition` is the gun as the factory made it, whatever is on it
	from the workbench: hitDamage makes damage out of its rate and its magazine, in whole hits, so a
	longer magazine would have come out as a weaker shot. What a part does against a rival, it does by
	the rate the gun fires at, and by how far (`reach`). What a caller took off the gun's own number (a broken
	window, a swing that catches a second one) comes off this as well; what it added does not.
]]
local function rivalDamage(
	baseDamage: number,
	region: string,
	definition: any,
	reach: number,
	ctx: DamageContext
): number
	local share = (ctx :: any).blastShare
	if isFiniteNumber(share) then
		return EveryManConfig.Blast * share
	end
	-- Before the weapon: a pool burns by the second, whatever was thrown.
	if ctx.damageType == Enums.DamageType.Fire then
		return baseDamage * EveryManConfig.Fire
	end
	if definition and definition.damage > 0 then
		local perHit, head = EveryManConfig.hitDamage(definition)
		return perHit
			* math.clamp(baseDamage / definition.damage, 0, 1)
			* reach
			* (if region == Enums.HitRegion.Head then head else 1)
	end
	return math.min(baseDamage, EveryManConfig.Unknown)
end

--[[ `named` is what this body should be CALLED: the kind's display name, with
     its elite tier's prefix when it has one. Passed in rather than derived here
     because the tier lives on the model as an attribute and this function has
     never been handed the model — and a second parameter is a far smaller change
     than a third reason for this helper to know about instances. ]]
local function pushKillFeed(
	attacker: Player,
	definition: any,
	named: string,
	ctx: DamageContext,
	isHeadshot: boolean
)
	local payload = {
		killer = attacker.Name,
		victim = named,
		weaponId = ctx.weaponId or "",
		headshot = isHeadshot,
	}

	if definition.isSpecial or definition.isBoss then
		headshotStreaks[attacker] = 0
		Remotes.Event.KillFeed:FireAllClients(payload)
		--[[ A boss going down is the loudest moment a round has, and until now it
		     was one more grey line in the kill feed. The whole team gets told,
		     because the whole team was fighting it — a Tank is the only enemy in
		     this game that four people work on together, and the payoff should be
		     shared the same way. Specials are deliberately NOT announced: three
		     Hunters in a wave would turn the notice line into a second kill
		     feed. ]]
		if definition.isBoss then
			--[[ Named by its TIER when it has one, for the same reason the arrival
			     callout is — "TANK DOWN" after a team has just spent two minutes
			     on a Harbinger reads as the ordinary Tank going down, and the one
			     fight worth telling somebody about ends with the same three words
			     as the one on wave 5. See InfectedConfig.EliteTiers. ]]
			Remotes.Event.Notice:FireAllClients({
				text = string.upper(named) .. " DOWN",
				tone = "Good",
				--[[ The client plays a stinger for this one. A flag rather than a
				     sound id, because which sound a notice makes is a client
				     presentation decision and the server has no business holding
				     an asset id. ]]
				sting = true,
			})
		end
		return
	end

	if not isHeadshot then
		headshotStreaks[attacker] = 0
		return
	end

	local streak = (headshotStreaks[attacker] or 0) + 1
	headshotStreaks[attacker] = streak
	if streak % HEADSHOT_STREAK_STEP == 0 then
		Remotes.Event.KillFeed:FireClient(attacker, payload)
	end
end

--[[
	── A SHOTGUN BLAST IS ONE SHOT, AND THE GORE ROLL NOW HEARS IT AS ONE ──────
	Every pellet comes through applyDamage on its own, and the gore roll used to
	run on whichever pellet happened to kill, with that pellet's overkill and
	nothing else. A pellet can only overkill by what it had to spare over the
	health left under it, and on a 50-health Common the killing pellet of a chest
	blast lands on 4 to 16 health: an overkill of 1 to 19, worth at most 0.21 of
	the 1.15 a gib needs. The rest of the blast then reached a body that was
	already dead, was refused, and counted for nothing. A point-blank blast that
	put 136 damage into a Common went to the roll as an overkill of 1.

	That is why close shotgun kills fell over in one piece. Modelled against
	GoreService:evaluate (a Common face on, the pellets spread the way
	ShotPattern spreads them), a chest kill at six studs came out clean 92% of
	the time with the Tactical Shotty, 95% with the M1014 and 89% with the
	DAO-12, because a chest has nothing to sever: a kill there that does not
	burst leaves nothing at all. (Inside ContactRange the pump Shotgun burst
	anyway on its gibPower alone, and the Sawn-Off with the slightest overkill
	on top, and only there: at 25 studs seven pump chest kills in ten were a
	clean fall or a lost limb.)

	So a multi-pellet shot now carries a tally, `ctx.shot`, from newShot, and a
	kill it makes is rolled once the whole blast has landed. Every later pellet
	of the same trigger pull that reaches that body adds the damage it would
	have done, worked out by the same arithmetic as any hit (applyDamage, which
	stops it short of the health write), and evaluate sees the blast's real
	overkill: everything the shot put into the body, less what the body had left
	when the shot began. In the score, GoreConfig.Scoring.OverkillRatioCap still
	caps it, so there a blast is worth no more than any other kill that is "very
	dead"; what changes is that a blast that emptied itself into a body counts
	as very dead instead of barely, and after that the weapon's gibPower
	decides (the M1014 and the DAO-12 went up to the Tactical's 0.55 to go with
	this; see GoreConfig.Scoring). The cap does not touch the other gate: a
	kind's own gibThreshold is weighed against the raw overkill, so it sees the
	whole blast too, and a full-health Spitter (threshold 60) bursts to any
	blast of 190 or more, which takes one through the head. Both
	are at arm's length only: from ShotgunGibRange out no blast bursts a body
	that can lose a limb, however much of it landed, and there the tally only
	decides whether a limb comes off (ShotgunGibsOnlyUpClose).
	The kill and its rewards never read the gore level, so this changes only
	what is left lying.

	Nothing else waits. The health write, the hitmarker, the kill feed and the
	death all happen on the killing pellet as before; only the roll and
	processKill are held, and only until the same trigger pull ends.
	BallisticsService settles the shot when its pellet loop ends, and a deferred
	settle backs that up, so a shot that threw half way through still gets its
	bodies. Single rounds, melee and explosions never carry a tally and roll on
	the spot as they always did.
]]
type PendingKill = {
	ctx: DamageContext,
	result: DamageResult,
	maxHealth: number,
	enchant: EnchantConfig.Enchant?,
	-- What the blast's later pellets would have done to this body.
	extra: number,
}

type Shot = {
	kills: { [Model]: PendingKill },
	order: { Model },
	settled: boolean,
	armed: boolean,
	--[[ The bodies its pellets have hit and not killed, from near enough to be knocked back:
	     how many each has had, and the first one's way and distance. Nil until there is one. ]]
	left: { [Model]: { pellets: number, direction: Vector3, distance: number } }?,
}

--[[ `value` as a tally, if it is a usable one: what a DamageContext's `shot`
     holds, or what a caller hands settleShot. ]]
local function asShot(value: any): Shot?
	if typeof(value) == "table" and typeof(value.kills) == "table" and typeof(value.order) == "table" then
		return value :: Shot
	end
	return nil
end

--[[
	The gore half of a kill: GoreService decides the level, the two rules that
	outrank it are applied on top, and the body is handed over. `overkill` is
	the shot's (see above); for anything but a blast it is result.overkill.
]]
local function rollGore(
	target: Model,
	ctx: DamageContext,
	result: DamageResult,
	maxHealth: number,
	enchant: EnchantConfig.Enchant?,
	overkill: number
)
	local gore = Registry.get("GoreService")

	-- Wrapped because a gore failure must not swallow the kill, the
	-- hitmarker, or the other bodies a blast is settling.
	local ok, level, severed = pcall(gore.evaluate, gore, target, ctx, overkill, maxHealth)
	if ok then
		result.goreLevel = if typeof(level) == "string" then level else Enums.GoreLevel.None
		result.severedPart = if typeof(severed) == "string" then severed else nil
	else
		warnOnce("evaluate", "GoreService:evaluate failed: " .. tostring(level))
		result.goreLevel = Enums.GoreLevel.None
	end

	-- GoreService implements this too; enforcing it here as well guarantees
	-- that an explosion is never a tidy ragdoll no matter which side of the
	-- scoring formula moves next. Where bodies stay whole processKill overrules both
	-- of these, throws the body that much harder instead, and corrects the result.
	if GoreConfig.Scoring.ExplosiveAlwaysGibs and ctx.damageType == Enums.DamageType.Explosive then
		result.goreLevel = Enums.GoreLevel.Gib
		result.severedPart = nil
	end

	--[[ SAVAGE takes bodies apart, whatever the scoring said. Enforced on the
	     same line the explosive rule is and for the same reason: the gore roll
	     weighs overkill against a threshold, and a weapon whose whole promise
	     is that it dismantles people must not quietly fail that promise on a
	     body that happened to have one health left. Costs nothing — the gib
	     path already exists and is already budgeted. ]]
	if enchant and enchant.alwaysGibs then
		result.goreLevel = Enums.GoreLevel.Gib
		result.severedPart = nil
	end

	local processed, err = pcall(gore.processKill, gore, target, ctx, result)
	if not processed then
		warnOnce("processKill", "GoreService:processKill failed: " .. tostring(err))
	end
end

-- One more pellet of this blast has gone into `target` and left it alive.
local function countLeft(shot: Shot, target: Model, ctx: DamageContext)
	if ctx.distance > HitFeelConfig.Blast.Within then
		return
	end
	local left = shot.left or {}
	shot.left = left
	local entry = left[target]
	if entry then
		entry.pellets += 1
	else
		left[target] = { pellets = 1, direction = ctx.direction, distance = ctx.distance }
	end
end

--[[ Rolls every kill a blast made, in the order it made them, once, and knocks back whoever it
     left standing. ]]
local function settle(shot: Shot)
	if shot.settled then
		return
	end
	shot.settled = true
	for _, target in shot.order do
		local kill = shot.kills[target]
		if kill then
			rollGore(
				target,
				kill.ctx,
				kill.result,
				kill.maxHealth,
				kill.enchant,
				kill.result.overkill + kill.extra
			)
		end
	end
	local infected = if shot.left then Registry.find("InfectedService") else nil
	if shot.left and infected and typeof(infected.knockBack) == "function" then
		for target, entry in shot.left do
			if not shot.kills[target] then
				pcall(infected.knockBack, infected, target, entry.direction, entry.distance, entry.pellets)
			end
		end
	end
end

--[[ A fresh tally for one trigger pull of a multi-pellet weapon. Put it on every
     pellet's DamageContext as `shot`, and settleShot it when the last pellet has
     been resolved. ]]
function DamageService:newShot(): Shot
	return { kills = {}, order = {}, settled = false, armed = false }
end

--[[ Whether `model` died to an earlier pellet of this same blast, which is the
     one kind of dead body a pellet is still sent to (and only to be counted). ]]
function DamageService:shotKilled(shot: any, model: Model): boolean
	local valid = asShot(shot)
	return valid ~= nil and not valid.settled and valid.kills[model] ~= nil
end

--[[ The blast has landed: roll the gore for every body it killed. Safe to call
     more than once; only the first call does anything. ]]
function DamageService:settleShot(shot: any)
	local valid = asShot(shot)
	if valid then
		settle(valid)
	end
end

--[[
	The funnel. Returns a DamageResult for EVERY path, rejected ones included, so
	that no caller anywhere has to branch on nil in the middle of a shotgun blast.

	`baseDamage` is the weapon's or attack's raw number — the caller does not
	pre-multiply anything. Every multiplier in the game is applied here.
]]
function DamageService:applyDamage(target: Model, baseDamage: number, ctx: DamageContext): DamageResult
	-- ── 1. reject a dead target or a nonsense context ────────────────────────
	if typeof(target) ~= "Instance" or not target:IsA("Model") or not target.Parent then
		return Types.blockedResult()
	end
	if not isFiniteNumber(baseDamage) or baseDamage <= 0 then
		return Types.blockedResult()
	end
	if typeof(ctx) ~= "table" then
		return Types.blockedResult()
	end

	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return Types.blockedResult()
	end

	--[[ A pellet arriving at a body that an earlier pellet of the SAME blast has
	     just killed. It still goes through every multiplier below, so what it
	     adds to that kill's gore roll is exactly the damage it would have done,
	     and then it stops short of the health write. See the note on a shotgun
	     blast above newShot. Any other dead body is refused here as always. ]]
	local shot = asShot((ctx :: any).shot)
	local pending = if shot and not shot.settled then shot.kills[target] else nil
	if not pending and not RigUtil.isAlive(target) then
		return Types.blockedResult(math.max(humanoid.Health, 0))
	end

	local player = Players:GetPlayerFromCharacter(target)
	local isSurvivor = player ~= nil

	local kind = target:GetAttribute(Attributes.Infected.Kind)
	local infectedDefinition = if typeof(kind) == "string" then InfectedConfig.get(kind) else nil
	if not isSurvivor and not infectedDefinition then
		-- Every infected carries FL_Kind (Attributes.Infected.Kind) from the moment
		-- it spawns. A humanoid model without one is a rig that skipped
		-- InfectedService, and guessing its resistance would hide that bug.
		warnOnce(
			"unknownTarget",
			string.format(
				"%q has a Humanoid but no %s attribute; damage refused",
				target.Name,
				Attributes.Infected.Kind
			)
		)
		return Types.blockedResult(math.max(humanoid.Health, 0))
	end

	-- A region that is not in the table would silently become a zero multiplier.
	local region = ctx.region
	if GameConfig.HitRegionMultipliers[region] == nil then
		region = Enums.HitRegion.Torso
		ctx.region = region
	end

	-- The server decides what friendly fire is. A caller could set this field to
	-- anything, and "was that a teammate" is not a client's call to make.
	local isFriendlyFire = isSurvivor and ctx.attacker ~= nil
	ctx.isFriendlyFire = isFriendlyFire

	local healthBefore = math.max(humanoid.Health, 0)

	-- ── 2. hit region ────────────────────────────────────────────────────────
	local blade = ctx.damageType == Enums.DamageType.Melee
	local worth = if blade then GameConfig.BladeRegionMultipliers else GameConfig.HitRegionMultipliers
	local damage = baseDamage * worth[region]
	if infectedDefinition and InfectedConfig.PeakBosses[kind] then
		damage = baseDamage
			* GameConfig.BossRegionMultipliers[region]
			* (if blade then GameConfig.BossBladeScale else 1)
	end
	local isRound = ctx.damageType == Enums.DamageType.Bullet or ctx.damageType == Enums.DamageType.Pellet
	if IN_STUDIO and not isSurvivor and ctx.attacker and isRound then
		damage *= gunShare()
	end

	--[[ ── 3. distance falloff, then penetration falloff ────────────────────────
	     How far it carries is the gun's as it was when it was fired, which the shot brings with it
	     (`definition`): by the time this runs its owner may hold another one, or the same one with
	     something else on it. Everything about a weapon that no part changes is still read by its id. ]]
	local definition = if typeof(ctx.weaponId) == "string" then WeaponConfig.get(ctx.weaponId) else nil
	local reach = 1
	if definition then
		local fired: any = (ctx :: any).definition or definition
		local distance = if isFiniteNumber(ctx.distance) then math.max(ctx.distance, 0) else 0
		reach = WeaponConfig.getFalloffMultiplier(fired, distance)

		local pierced = if isFiniteNumber(ctx.piercedCount)
			then math.max(math.floor(ctx.piercedCount), 0)
			else 0
		if pierced > 0 then
			reach *= fired.penetrationFalloff ^ pierced
		end
		damage *= reach
	end

	--[[
		── 3b. THE ENCHANTMENT ON THE WEAPON THAT FIRED ─────────────────────────
		A boss dropped a book, somebody put it on this gun, and this is where that
		stops being a label and starts being damage. See EnchantService, which
		owns which weapon carries what; this only asks.

		HERE, and the position is chosen rather than convenient. After the hit
		region and both falloffs, so it scales what the shot ACTUALLY achieved at
		that range through that many bodies rather than the weapon's headline
		number — a Savage rifle at the far end of its falloff gets 40% more of a
		reduced number, which is the honest reading of "this weapon hits harder".
		Before resistance and difficulty, so a Tank's damageResistance still
		applies to the enchanted total and an enchantment can never be a way
		around a body's armour.

		Survivors are excluded, and not as a safety check: friendly fire is
		blocked outright below, but a team that turns it on must not find that
		the boss reward is also a better way to kill each other. An enchantment is
		something you point at the horde.

		Resolved once per hit rather than cached on the player: the lookup is
		three table reads, and a cache would have to be invalidated on every
		pickup, drop, swap and round reset — four chances to hand somebody a
		multiplier for a gun they no longer hold.
	]]
	local enchant: EnchantConfig.Enchant? = nil
	if not isSurvivor and ctx.attacker ~= nil and typeof(ctx.weaponId) == "string" then
		local enchants = Registry.find("EnchantService")
		if enchants and typeof(enchants.forWeapon) == "function" then
			local found = enchants:forWeapon(ctx.attacker, ctx.weaponId)
			if typeof(found) == "table" then
				enchant = found
				damage *= found.damageScale
			end
		end
	end

	-- ── 4. resistance, friendly fire, difficulty ─────────────────────────────
	if isSurvivor then
		local difficulty = difficultyProfile()
		if isFriendlyFire and ctx.attacker ~= player and Rivals.isOn() then
			--[[ Nobody's friend. Not while either of them has only just come back, nor before
			     the fight is open or after it is won: then it is refused, and nobody is told
			     off for it. Your own blast goes by the rules below, as in every mode. ]]
			if not Rivals.canHurt(ctx.attacker, player :: Player) then
				return Types.blockedResult(healthBefore)
			end
			damage = rivalDamage(baseDamage, region, definition, reach, ctx)
			local applied: any = ctx
			-- SurvivorService would scale it down once more.
			applied.friendlyFireApplied = true
		elseif isFriendlyFire then
			--[[
				Friendly fire, off.

				Blocked outright rather than scaled down. At any non-zero multiplier
				the answer to "can a teammate kill me" is still yes given enough
				bullets, and on a public server that is a griefing tool before it is
				a tension. The arithmetic below is left intact behind the flag
				because L4D's friendly fire IS the thing that makes a doorway
				frightening — this is a deployment decision, not a deletion.

				The shooter is told, because the alternative silence reads as a
				broken gun: no damage, no hitmarker, no gore, no explanation.
			]]
			--[[ Your OWN blast and your own fire still hurt you. `isFriendlyFire`
			     counts self-damage — a molotov's fire names its thrower as the
			     attacker — and blocking that too would make throwables free to
			     stand in, which deletes the one thing that makes throwing one a
			     decision. Teammates are protected from a player; a player is not
			     protected from themselves. ]]
			if not GameConfig.Survivor.FriendlyFireEnabled and ctx.attacker ~= player then
				warnFriendlyFire(ctx.attacker, ctx.damageType)
				return Types.blockedResult(healthBefore)
			end

			-- Melee is 0.0 on purpose: swinging a machete in a doorway full of
			-- teammates has to stay the correct panic response, not a team wipe.
			if ctx.damageType == Enums.DamageType.Melee then
				damage *= GameConfig.Survivor.FriendlyFireMeleeMultiplier
			else
				-- DirectorConfig's per-difficulty friendly fire supersedes the
				-- GameConfig default. Normal's is 0.25 — the same number — so the
				-- default game is unchanged either way.
				local multiplier = difficulty.friendlyFire
				if not isFiniteNumber(multiplier) then
					multiplier = GameConfig.Survivor.FriendlyFireMultiplier
				end
				damage *= multiplier
			end
			-- SurvivorService:damage scales friendly fire too, and skips it when
			-- this flag is set. Nothing was setting it, so every teammate hit was
			-- taking 0.25 twice and landing at 6% — friendly fire was effectively
			-- off, and friendly fire is what makes a doorway frightening. Every
			-- call site builds a fresh DamageContext per hit (one per pellet of a
			-- blast), so this cannot leak onto a later hit.
			(ctx :: any).friendlyFireApplied = true
		else
			-- Infected and the world hit harder on higher difficulties. Normal is
			-- 1.0, so this is a no-op in the default game.
			local multiplier = difficulty.infectedDamage
			if not isFiniteNumber(multiplier) then
				multiplier = 1
			end
			damage *= multiplier

			--[[
				Then the player's OWN difficulty, on top of the Director's.

				Two different questions, which is why they multiply rather than one
				replacing the other: the Director's number is how hard this round
				is for everybody, and this one is how much of that a particular
				player asked to be spared. It reads the attribute rather than a
				table so there is one authority — the server wrote it, from a value
				it coerced itself, and nothing on the client can move it.

				Applied here and nowhere else, so it can only ever touch damage
				coming IN. A survivor's outgoing damage, their teammates' health and
				the Director's pacing are all untouched by it.
			]]
			local by = ctx.attackerModel
			if by and by:GetAttribute(Attributes.Infected.Kind) == Enums.Infected.Common then
				local survivors = Registry.find("SurvivorService")
				if
					survivors
					and typeof(survivors.wasHeld) == "function"
					and survivors:wasHeld(player, GameConfig.HeldGrace)
				then
					damage *= GameConfig.HeldTakesFromCommons
				end
			end

			-- Not against rivals: everybody meets the same zombies there.
			if not Rivals.isOn() then
				damage *= personalDamageScale(player)
			end
		end
	else
		damage *= (infectedDefinition :: any).damageResistance
		-- Whoever holds somebody is busy, and comes off them the sooner for it. Not in VERSUS, where a player is in him
		-- and none of the health that makes up for it is given (GameModeConfig.SpecialHealth).
		if
			infectedDefinition.isSpecial
			and not infectedDefinition.isBoss
			and Workspace:GetAttribute(Attributes.Game.Mode) ~= "Versus"
		then
			local survivors = Registry.find("SurvivorService")
			if survivors and typeof(survivors.heldBy) == "function" and survivors:heldBy(target) then
				damage *= GameConfig.HolderTakes
			end
		end
	end

	-- ── 5. headshotAlwaysKills. Nobody has it today; see the header. ─────────
	if
		infectedDefinition
		and region == Enums.HitRegion.Head
		and (infectedDefinition :: any).headshotAlwaysKills
		and damage < healthBefore
	then
		-- Raised to EXACTLY the remaining health, never higher: lethal without
		-- inventing overkill the shot did not earn, so the gore roll still tells
		-- a pistol tap and a point-blank shotgun blast apart.
		damage = healthBefore
	end

	if damage <= 0 then
		return Types.blockedResult(healthBefore)
	end

	--[[ The blast's later pellet, worked out in full and counted, never written:
	     the body is already dead. Not routed to InfectedService, so its one
	     multiplier of its own (Vulnerable) is left out, which can never matter
	     here: only the Tank and the Metallic set it, and neither ever comes
	     apart. No hitmarker either, as for any dead body. ]]
	if pending then
		pending.extra += damage
		return Types.blockedResult(0)
	end

	-- ── 6. route to the service that owns the body ───────────────────────────
	local raw: any
	if isSurvivor then
		local survivors = Registry.get("SurvivorService")
		raw = survivors:damage(player, damage, ctx)
	else
		local infected = Registry.get("InfectedService")
		raw = infected:damage(target, damage, ctx)
	end

	local result = coerceResult(raw, healthBefore, humanoid, damage, not isSurvivor)
	if result.blocked then
		return result
	end

	-- ── 7. gore ──────────────────────────────────────────────────────────────
	-- Survivors are excluded on purpose: a dead survivor is still a defib target
	-- and their body belongs to SurvivorService until the round says otherwise.
	-- Not in EVERY MAN FOR THEMSELVES: nobody comes for them there, and a rival goes
	-- down like anything else that is shot.
	if result.killed and (not isSurvivor or Rivals.isOn()) then
		local maxHealth = math.max(humanoid.MaxHealth, 1)
		if shot and not shot.settled then
			--[[ Held until the blast has landed, so the roll can count the
			     pellets still on their way into this body. See the note on a
			     shotgun blast above newShot. ]]
			shot.kills[target] = {
				ctx = ctx,
				result = result,
				maxHealth = maxHealth,
				enchant = enchant,
				extra = 0,
			}
			table.insert(shot.order, target)
			if not shot.armed then
				shot.armed = true
				-- The backstop for a shot whose caller never settles it: the end
				-- of this resumption cycle, after the whole trigger pull.
				task.defer(settle, shot)
			end
		else
			rollGore(target, ctx, result, maxHealth, enchant, result.overkill)
		end
	elseif
		result.dealt > 0 and (not isSurvivor or (Rivals.isOn() and isFriendlyFire and ctx.attacker ~= player))
	then
		-- Blood on a hit that did not kill. GoreService owns the blood on a kill
		-- (processKill sprays its own), so this is the only path that would
		-- otherwise leave a wounded body dry. It is throttled by
		-- GoreConfig.Budget.MaxGoreEventsPerSecond on the far side.
		local gore = Registry.find("GoreService")
		if gore and typeof(gore.spawnBlood) == "function" then
			local scale = math.clamp(result.dealt / math.max(humanoid.MaxHealth, 1), MIN_BLOOD_SCALE, 1)
			gore:spawnBlood(ctx.hitPosition, ctx.hitNormal, ctx.direction, scale, target, ctx)
		end
	end

	--[[ A round that left it alive breaks its step (HitFeelConfig). Bullets and pellets only:
	     fire comes four times a second, and a blade and a blast have a push of their own. ]]
	if isRound and not isSurvivor and result.dealt > 0 and not result.killed then
		local infected = Registry.find("InfectedService")
		if infected and typeof(infected.flinch) == "function" then
			pcall(infected.flinch, infected, target, region)
		end
		if shot and not shot.settled then
			countLeft(shot, target, ctx)
		end
	end

	--[[
		── INCENDIARY ROUNDS ────────────────────────────────────────────────────
		The team bought fire, so a survivor's bullet lights what it hits.

		Here rather than in BallisticsService because this is the funnel every
		bullet and pellet already comes through, with the attacker, the damage
		type and the target's kind all resolved. Doing it at the muzzle would
		mean re-deciding all three.

		Three guards, and each one is load-bearing:
		  * BULLETS ONLY. A melee swing, a molotov, an explosion and a special's
		    claw all reach this function too, and "your machete sets things
		    alight" is a different purchase nobody bought.
		  * NEVER A BOSS. A Tank's burnDamagePerSecond is 80 against everything
		    else's 25-45, because fire is the intended answer to a Tank and a
		    molotov is what delivers it. Keeping one permanently alight for the
		    price of shooting it is 80 free damage a second, on top of what the
		    guns do. See RequisitionConfig.IncendiarySkipsBosses.
		  * AFTER THE DAMAGE. Igniting a body the shot already killed is wasted
		    work and a flame on a corpse.
	]]
	--[[ Two ways to set something alight, and they answer the same three rules.
	     The requisition is a team-wide purchase that makes every bullet
	     incendiary; the weapon flag is one gun that always was. Neither may light
	     a boss, for the reason above. ]]
	local weaponIgnites = false
	if typeof(ctx.weaponId) == "string" then
		local weapon = WeaponConfig.get(ctx.weaponId)
		weaponIgnites = weapon ~= nil and weapon.ignites == true
	end

	if
		not isSurvivor
		and result.dealt > 0
		and not result.killed
		and isRound
		and ctx.attacker ~= nil
		and (weaponIgnites or RequisitionConfig.isActive(Workspace, "Incendiary"))
		and not (RequisitionConfig.IncendiarySkipsBosses and infectedDefinition and infectedDefinition.isBoss)
	then
		local infected = Registry.find("InfectedService")
		if infected and typeof(infected.ignite) == "function" then
			pcall(infected.ignite, infected, target, ctx.attacker, ctx.weaponId)
		end
	end

	--[[
		── WHAT THE ENCHANTMENT DOES ON CONTACT ─────────────────────────────────
		Beside the incendiary block above, because it answers the same question
		with the same three facts already resolved — who hit it, what with, and
		what it is.

		AFTER the damage, so nothing here fires at a body the hit already killed.
		Lighting a corpse and chilling a corpse are both wasted work, and the
		siphon is a fraction of damage DEALT, which is not a number that exists
		until the hit has landed.
	]]
	if enchant and not isSurvivor and result.dealt > 0 then
		local isBoss = infectedDefinition ~= nil and infectedDefinition.isBoss

		--[[
			EMBER lights what it hits — and never a boss.

			The rule is inherited from incendiary rounds directly above, and it is
			the same trap: `ignite` reads burnDamagePerSecond off the TARGET, and a
			Tank's is 80 against every ordinary body's 25-45 because fire is the
			intended answer to a Tank and a molotov is what delivers it. A sword
			that lights one would deliver a molotov's full rate per swing, with no
			throw and no cooldown, forever.

			See EnchantConfig's header for the long version, and the Metallic's
			note in InfectedConfig for the boss that exists to take fire away from
			a team that opens every fight with it.
		]]
		if enchant.ignites and not result.killed and not (enchant.igniteSkipsBosses and isBoss) then
			local infected = Registry.find("InfectedService")
			if infected and typeof(infected.ignite) == "function" then
				pcall(infected.ignite, infected, target, ctx.attacker, ctx.weaponId)
			end
		end

		--[[
			FROSTBITE slows it, bosses included.

			The one enchantment allowed to touch a boss, and allowed precisely
			because a slow has no damage term — there is no rate to exploit and no
			amount of hitting a Tank with it that adds up to killing one. A boss
			shrugs off chillBossResistance of it, which is the number CryoBlast
			already uses: a Tank you can still outrun and cannot ignore.
		]]
		if enchant.chillScale and enchant.chillSeconds and not result.killed then
			--[[ Through InfectedService:getBrain, which is the one way anything
			     outside the Infected folder reaches a brain — the same call
			     AbilitySupport.brainOf makes for CryoBlast. ]]
			local infected: any = Registry.find("InfectedService")
			local brain = nil
			if infected and typeof(infected.getBrain) == "function" then
				local found, value = pcall(infected.getBrain, infected, target)
				brain = if found then value else nil
			end
			if brain and typeof(brain.chill) == "function" then
				--[[ chillScale is the speed the target KEEPS, so a boss keeps more
				     of it: the resistance lifts the fraction back toward 1 rather
				     than scaling the slow, which is the same arithmetic CryoBlast
				     does one line at a time. ]]
				local keep = enchant.chillScale
				if isBoss and enchant.chillBossResistance then
					keep += (1 - keep) * enchant.chillBossResistance
				end
				pcall(brain.chill, brain, math.clamp(keep, 0.05, 1), enchant.chillSeconds)
			end
		end

		--[[
			LEECH returns a share of what was DEALT.

			Dealt, not rolled: a shot into a body with four health left heals four,
			not the rifle's thirty-four, or a horde of nearly-dead Commons would be
			a medkit that never runs out. Capped per hit as well, or a rocket into
			a Tank is a full heal.

			`temporary = false` — this is real health. Temporary health drains, and
			a weapon whose promise is that it keeps you standing handing out a bar
			that empties on its own would read as broken rather than as a nuance.
		]]
		if enchant.siphon and ctx.attacker and ctx.attacker.Parent then
			local healed = result.dealt * enchant.siphon
			if enchant.siphonMaxPerHit then
				healed = math.min(healed, enchant.siphonMaxPerHit)
			end
			if healed > 0 then
				local survivors = Registry.find("SurvivorService")
				if survivors and typeof(survivors.heal) == "function" then
					pcall(survivors.heal, survivors, ctx.attacker, healed, false)
				end
			end
		end
	end

	-- ── 8. feedback ──────────────────────────────────────────────────────────
	local isHeadshot = region == Enums.HitRegion.Head
	-- A gun's round says which trigger pull it came from; nothing else has one.
	local seed = (ctx :: any).seed

	local attacker = ctx.attacker
	if attacker and attacker.Parent then
		local survivors = Registry.find("SurvivorService")
		local inSlide = result.killed and not isSurvivor and survivors ~= nil and survivors:isSlideKill(ctx)
		-- The hitmarker is the player's only proof the server agreed with them.
		-- It goes out immediately and carries the real, post-multiplier number.
		--[[ `kind` rides along on a KILL only, and is what lets the client weight
		     the feedback to the thing that died. A Common and a Tank produce the
		     same hitmarker today, which is the single flattest thing about
		     killing here: the moment that should land hardest in the whole game
		     is indistinguishable from the three hundred that should not.

		     Sent from the server rather than read off the model client-side
		     because by the time this arrives the body is a corpse the client may
		     already have released. Empty for a survivor and for a hit that did
		     not kill — the client treats absent as Common. ]]
		Remotes.Event.HitConfirmed:FireClient(attacker, {
			region = region,
			damage = result.dealt,
			killed = result.killed,
			isHeadshot = isHeadshot,
			-- Who it was, on every hit on another player. Only EVERY MAN FOR THEMSELVES has them.
			rival = if player and player ~= attacker then player.DisplayName else nil,
			position = ctx.hitPosition,
			-- Which shot of theirs, so that a hit their screen drew nothing for is heard from this.
			shot = seed,
			--[[ What did it, so the client can give a melee connect its own weight.
			     A bullet's feedback is the recoil and the report; a swing has
			     nothing that distinguishes hitting from missing. ]]
			damageType = ctx.damageType,
			--[[ Unlike `kind`, this rides on EVERY hit, not only a kill.

			     A Tank takes fifty rounds before it dies, and all fifty of them
			     currently feel exactly like shooting a Common — the one fight in
			     the game built around a body that does not go down has no
			     feedback that says so until the moment it does. The client turns
			     this into GoreConfig.HitStop.BossHitSeconds, which was in the
			     config with nothing reading it. ]]
			isBoss = infectedDefinition ~= nil and infectedDefinition.isBoss == true,
			kind = if result.killed and not isSurvivor
				then target:GetAttribute(Attributes.Infected.Kind)
				else nil,
			-- On a kill made in a slide, and absent from every other: what SLIDE KILL is drawn from.
			inSlide = if inSlide then true else nil,
			-- The word a melee finisher earned (MeleeKills), on that kill and no other.
			finisher = if result.killed and (ctx :: any).melee then (ctx :: any).melee.word else nil,
			--[[ WHICH boss, on a boss hit and never on anything else. The client
			     adds a boss's hits into one damage number, and `isBoss` alone
			     cannot tell it that a Tank pack is two Tanks, or that the Witch
			     somebody just startled is not the Tank they were shooting — so a
			     fight against two of them read as one number that belonged to
			     neither. The model rather than a position because a charging
			     Tank covers more ground between two slow rounds than two Tanks
			     standing side by side are apart.

			     It can arrive as nil. A client resolves the reference only if it
			     has that model, so one that never reached it or is already gone
			     comes through as nothing, and the client then counts that hit as
			     it always did. Bosses only, so the other three hundred hits a
			     round carry no reference at all. ]]
			boss = if infectedDefinition ~= nil and infectedDefinition.isBoss == true then target else nil,
		})
	end

	if isSurvivor and player then
		Remotes.Event.DamageTaken:FireClient(player, {
			amount = result.dealt,
			sourcePosition = sourcePositionFor(ctx),
			damageType = ctx.damageType,
		})
	end

	if result.killed and not isSurvivor and attacker and attacker.Parent then
		--[[ Named by its TIER when it has one. "TANK DOWN" after a team has just
		     spent two minutes on a Harbinger reads as the ordinary Tank going
		     down, and the one fight in the round worth telling somebody about
		     would end with the same three words as the one on wave 5. The kill
		     feed gets the same name, so the two agree. ]]
		local killedTier = InfectedConfig.elite(target:GetAttribute(Attributes.Infected.Elite))
		local killedName = if killedTier
			then killedTier.titlePrefix .. " " .. (infectedDefinition :: any).displayName
			else (infectedDefinition :: any).displayName
		pushKillFeed(attacker, infectedDefinition :: any, killedName, ctx, isHeadshot)
	end

	-- The bone/flesh split is not decoration: it is the only audible existence
	-- the head's multiplier has.
	local audio = Registry.find("AudioService")
	if audio then
		local key = if isHeadshot then "Bone" else "Flesh"
		-- A gun's own shooter heard it as they fired (Effects/HitFeel), or hears it with HitConfirmed.
		audio:playAt(AudioConfig.Impact[key], ctx.hitPosition, nil, if seed then attacker else nil)
	end

	-- ── the Director's read on how the fight is going ────────────────────────
	-- find(), not get(): damage has to keep working before the Director boots.
	local director = Registry.find("DirectorService")
	if director then
		if isSurvivor and player and result.dealt > 0 then
			director:addIntensity(player, result.dealt * DirectorConfig.Intensity.DamageTakenWeight)
		end
		if result.killed and not isSurvivor and attacker then
			-- Negative on purpose. Killing things calms the read slightly, which
			-- is what makes clearing a horde feel like earning the next lull.
			director:addIntensity(attacker, -DirectorConfig.Intensity.KillRelief)
		end
	end

	DamageService.damageDealt:fire(target, result, ctx)
	return result
end

--[[
	Radial damage. Falls off linearly to nothing at the rim and requires a
	sightline, so a wall genuinely protects you — a pipe bomb that kills through
	a floor is the single fastest way to make a level feel arbitrary.

	`ctx` supplies the attacker and weapon; the region, position, direction and
	distance are rewritten per target. Returns how many targets were damaged.
]]
function DamageService:applyExplosion(
	position: Vector3,
	radius: number,
	damage: number,
	ctx: DamageContext
): number
	if typeof(position) ~= "Vector3" or not isFiniteNumber(radius) or radius <= 0 then
		return 0
	end
	if not isFiniteNumber(damage) or damage <= 0 then
		return 0
	end

	local context: DamageContext = if typeof(ctx) == "table" then ctx else Types.newDamageContext()

	-- Fire is routed through here too (a molotov burst), and GoreConfig says a
	-- burned body stays recognisably a body, so its damage type survives intact.
	local damageType = if context.damageType == Enums.DamageType.Fire
		then Enums.DamageType.Fire
		else Enums.DamageType.Explosive

	local candidates: { Model } = {}

	local infected = Registry.find("InfectedService")
	if infected and typeof(infected.getAlive) == "function" then
		for _, model in infected:getAlive() do
			table.insert(candidates, model)
		end
	end

	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getSurvivorCharacters) == "function" then
		for _, model in survivors:getSurvivorCharacters() do
			table.insert(candidates, model)
		end
	end

	-- Bodies never shield each other. Standing behind a Common has to be worse
	-- than standing behind a wall, or players learn to use the horde as cover.
	local ignore: { Instance } = table.clone(candidates :: any)

	--[[
		A blast never hits the body that made it, and one an INFECTED made never
		hits the horde.

		This function was written for the survivors' explosives — rockets, pipe
		bombs, the airstrike — where every infected in range is the point and the
		thrower is a Player in ctx.attacker. Two specials reuse it for their own
		blasts so that cover works against them: the Metallic's ground pound and
		the Tank's rock. Neither has a Player attacker, only ctx.attackerModel,
		and the candidate list is every live body. So the pound — centred on the
		Metallic's own root, at distance zero, in line of sight of itself — dealt
		its full damage to the Metallic every time it landed; and both blasts
		chewed through the Commons around their target, gibbing them as
		Explosive, and could knock health off a mourning Witch, whose disturbance
		check reads that as being shot and blames the nearest survivor.

		Told apart by FL_Kind, which every infected carries from the moment it
		spawns — the same test applyDamage itself uses to know what it hit.
	]]
	local sourceModel = context.attackerModel
	local infectedSource = context.attacker == nil
		and typeof(sourceModel) == "Instance"
		and sourceModel:GetAttribute(Attributes.Infected.Kind) ~= nil

	local damaged = 0
	for _, model in candidates do
		if model == sourceModel then
			continue
		end
		if infectedSource and model:GetAttribute(Attributes.Infected.Kind) ~= nil then
			continue
		end
		if not RigUtil.isAlive(model) then
			continue
		end
		local root = RigUtil.getRoot(model)
		if not root then
			continue
		end

		local delta = root.Position - position
		local distance = delta.Magnitude
		if distance > radius then
			continue
		end

		local exposed = RaycastUtil.hasLineOfSight(position, root.Position, ignore)
			or RaycastUtil.hasLineOfSight(position, root.Position + EXPLOSION_HEAD_OFFSET, ignore)
		if not exposed then
			continue
		end

		local falloff = math.clamp(1 - distance / radius, 0, 1)
		local amount = damage * falloff
		if amount <= 0 then
			continue
		end

		local direction = if distance > EPSILON then delta.Unit else Vector3.yAxis
		local result = self:applyDamage(
			model,
			amount,
			Types.newDamageContext({
				attacker = context.attacker,
				attackerModel = context.attackerModel,
				weaponId = context.weaponId,
				damageType = damageType,
				--[[ Where the blast was, so the victim's damage arrow points at
				     something they can move away from. Without it every blast fell
				     back to the attacker: a survivor hit by their own pipe bomb got
				     an arrow pointing at themselves, and a Tank rock pointed at the
				     Tank rather than where it landed. ]]
				sourcePosition = context.sourcePosition or position,
				-- A blast has no aim. Charging it the head's multiplier because
				-- a rig's head happened to be nearest would make grenades random.
				region = Enums.HitRegion.Torso,
				hitPosition = root.Position - direction * math.min(distance, root.Size.Magnitude),
				hitNormal = -direction,
				direction = direction,
				distance = distance,
				piercedCount = 0,
				-- What it is worth against a rival, whoever's blast it is (rivalDamage).
				blastShare = if damageType == Enums.DamageType.Fire then nil else falloff,
			} :: any)
		)

		if not result.blocked then
			damaged += 1
		end
	end

	--[[
		And the world: windows blown out, crates and barricades smashed, loose
		props thrown. Every explosion in the game ends in this function — pipe
		bomb, both RPGs, the airstrike, the Tank's rock, the Metallic's pound —
		which is why the hook is here rather than in each of them.

		AFTER the bodies, and that order is the point: the sightline test above
		still sees every window intact, so a pane shields whoever is behind it
		from THIS blast before this blast breaks it. The next one gets through.

		Not for fire. A burning pool routed through here is heat, not a pressure
		wave, and a molotov that threw the furniture would be throwing it on
		every tick it burned.
	]]
	if damageType ~= Enums.DamageType.Fire then
		local destruction = Registry.find("DestructionService")
		if destruction and typeof(destruction.blast) == "function" then
			destruction:blast(position, radius, damage)
		end
	end

	return damaged
end

Registry.register("DamageService", DamageService)

return DamageService
