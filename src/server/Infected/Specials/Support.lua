--!strict
--[[
	Support — the parts every special infected does the same way.

	Five specials grew up side by side and converged on the same ten helpers,
	character for character: how you stand the common AI down before scripting a
	body, how you yaw toward a point without cheating the definition's turn
	speed, how you ask whether a shove has already answered you, how you deal
	damage as a special rather than as a bullet. Ten functions across five files
	is forty copies of the same decision, and the copies had already started to
	drift — `playSound` existed in two spellings that did the same thing.

	Everything here is the version that was IDENTICAL in every file it appeared
	in. Nothing has been generalised on the way through and nothing has grown a
	parameter to serve a caller that did not need one: this is a move, not a
	redesign, so a special that behaved a certain way yesterday behaves that way
	today. Where files genuinely disagreed — `ensure`, `pickTarget`, `launch`,
	`backToStalk` — the function stays private to each of them, because those
	differences ARE the creature.

	── WHAT HAS BEEN ADDED SINCE ───────────────────────────────────────────────
	The rule above still holds for the moves. What has grown here is the shared
	READ: how a special decides who to go for. Every one of them was doing that
	alone with some flavour of "nearest", which is how four specials ended up
	committed to the same survivor while the one who had wandered off stood
	untouched. `isolationOf`, `crowdAround`, `claim`/`claimBias` and `blindBias`
	are that decision, factored out — the scoring is shared, and what each
	creature DOES with the score is still its own.

	And the TELLS, for the opposite reason: what warns a player has to be the same
	from all of them. `telegraph` puts the arms up for every wind-up, and
	`playSound` sends the words that go with a sound to whoever reads captions.
	`act` says what a body is doing, for its kind's own poses
	(Config/InfectedPoses): one with a file there says it with its whole body,
	and its arms are left to that.

	── THE BRAIN IS AN OPAQUE HANDLE ───────────────────────────────────────────
	InfectedService owns the brain and hands it here as `any`. Every call into it
	is guarded, so a special still behaves like an ordinary infected when a hook
	it expects is missing rather than erroring out mid-pounce and leaving a body
	frozen in a scripted phase forever. That rule is the reason these are worth
	sharing: it is easy to forget once per file.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Types = require(Shared.Types)

local Support = {}

-- ── the brain ───────────────────────────────────────────────────────────────

--[[ Stands the common AI down so a scripted phase can drive the body. ]]
function Support.pauseBrain(brain: any)
	if not brain then
		return
	end
	if typeof(brain.pause) == "function" then
		brain:pause()
	end
	-- pause() stands the common AI down but does not cancel a Humanoid:MoveTo it
	-- already issued, and a stale walk order keeps steering the body for several
	-- seconds. stop() is the brain's own way to drop it.
	if typeof(brain.stop) == "function" then
		brain:stop()
	end
end

function Support.resumeBrain(brain: any)
	if brain and typeof(brain.resume) == "function" then
		brain:resume()
	end
end

--[[ Arms up for the length of a wind-up, so every special says "an attack is
     coming" with the one sign the Commons already teach. Call it AFTER
     pauseBrain, which lowers them. They come down when the time is up; 0, or
     resumeBrain, brings them down sooner. See InfectedBrain:telegraph. ]]
function Support.telegraph(brain: any, seconds: number)
	if brain and typeof(brain.telegraph) == "function" then
		brain:telegraph(seconds)
	end
end

--[[ What the body is doing from now on, for whoever draws it: `name` is an act of
     Config/InfectedPoses/<Kind>.lua, `arg` what it takes, mostly the seconds it has. Say it at
     every change of phase and at every beat of one that repeats, and nil when nothing in
     particular goes on any more. resumeBrain says nil by itself: what should still play out
     after that (the end of a swing) is said after it. See InfectedBrain:act. ]]
function Support.act(brain: any, name: string?, arg: any?)
	if brain and typeof(brain.act) == "function" then
		brain:act(name, arg)
	end
end

--[[ Why it does not go for anybody just now, in one word: "NotYet", "Nobody" (whom it could grab), "Far", "NoWay"
     or "Near". For whoever plays this body and has pressed for nothing (Round/VersusService says it to them), and
     for nobody else. ]]
function Support.deny(brain: any, why: string)
	if brain then
		brain.why = why
	end
end

--[[ No claw for `seconds`: a body that has only just come off somebody, or is still rolling, has
     to be done with that first. The brain claws as soon as it has the body back otherwise, and
     somebody who stepped aside would be hit out of the middle of a roll. ]]
function Support.rest(brain: any, seconds: number)
	if brain and typeof(brain.attackReadyAt) == "number" then
		brain.attackReadyAt = math.max(brain.attackReadyAt, os.clock() + seconds)
	end
end

--[[ Something short on top of the act that goes on. See InfectedBrain:also. ]]
function Support.also(brain: any, name: string, arg: any?)
	if brain and typeof(brain.also) == "function" then
		brain:also(name, arg)
	end
end

--[[ A shove that ends an attack: the body is thrown the way it was pushed and takes `seconds`
     to come back from it. ]]
function Support.topple(brain: any, seconds: number)
	Support.act(brain, "topple", string.format("%.2f,%d", seconds, if brain then brain.shoveWay or 0 else 0))
end

--[[ Somebody else carries this body: its legs hang instead of running in the air. Every
     frame of a ride; it is over by itself when the calls stop. See InfectedBrain:ride. ]]
function Support.ride(brain: any)
	if brain and typeof(brain.ride) == "function" then
		brain:ride()
	end
end

function Support.setBrainTarget(brain: any, target: Model?)
	if brain and typeof(brain.setTarget) == "function" then
		brain:setTarget(target)
	end
end

--[[ A shove has to answer a special the way it answers a Common: whatever it was
     doing stops. InfectedService:stagger freezes the body through the brain but
     cannot interrupt a scripted phase from outside, so the phase has to ask. ]]
function Support.isStaggered(brain: any): boolean
	return brain ~= nil and typeof(brain.isStaggered) == "function" and brain:isStaggered() == true
end

--[[ Yaw toward a point at the definition's turnSpeed.

     Always deferred to the brain, which applies the definition honestly. This is
     the field that makes a Charger dodgeable — 95 degrees a second is
     deliberately clumsy — and a special that turned instantly here would be
     quietly ignoring the number that balances it. The direct write is only the
     fallback for a body with no brain attached. ]]
function Support.faceTowards(brain: any, root: BasePart, position: Vector3, dt: number)
	if brain and typeof(brain.faceTowards) == "function" then
		brain:faceTowards(position, dt)
		return
	end
	local flat = Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z)
	if flat.Magnitude > 0.05 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
	end
end

-- ── who is going for whom ───────────────────────────────────────────────────

--[[
	── THE PROBLEM ─────────────────────────────────────────────────────────────
	Every special picked its victim alone, and they all used some flavour of
	"nearest". Four survivors, three specials, and all three would commit to the
	same person — the one at the front — while the survivor who had wandered off
	on their own, the one the whole special roster exists to punish, stood
	untouched. Worse, two of the three were wasted by definition: a survivor
	already pinned by a Hunter cannot be ridden by a Jockey, so the Jockey spent
	its life and its spawn cost arriving at a fight that was already over.

	── THE FIX IS A BIAS, NOT A LOCK ───────────────────────────────────────────
	A special about to commit says so, and everybody else's scoring quietly
	prefers somebody else. Deliberately a multiplier and not a filter: with two
	survivors and four specials alive, a hard lock would leave half the roster
	standing around with nobody legal to attack, which is a worse failure than
	two Hunters going for the same person. So a claimed survivor is not
	forbidden, only expensive — CLAIM_BIAS worth of expensive, which across a
	room is far enough to send the second Hunter at the other guy.

	── AND IT EXPIRES ──────────────────────────────────────────────────────────
	A claim is renewed while a special is actually committed and times out on its
	own. Nothing here may depend on a special remembering to let go: a body that
	dies mid-pounce, is staggered into a different phase, or is despawned by a
	round ending must not leave a survivor permanently unattractive to the whole
	roster. The table is weak-keyed for the same reason.
]]
local CLAIM_TTL = 10
local CLAIM_BIAS = 3.0

local claims = (setmetatable({}, { __mode = "k" }) :: any) :: { [Model]: { player: Player, until_: number } }

--[[ Says "I am going for this one", and renews it. Safe to call every frame:
     the entry is rewritten rather than accumulated. ]]
function Support.claim(model: Model, player: Player?)
	if not player then
		claims[model] = nil
		return
	end
	claims[model] = { player = player, until_ = os.clock() + CLAIM_TTL }
end

function Support.unclaim(model: Model)
	claims[model] = nil
end

--[[
	How much worse this survivor is as a target because somebody else is already
	going for them: 1 for nobody, CLAIM_BIAS when another live special has
	committed. Multiply a distance-style score by it — lower being better is the
	convention every pickTarget in this folder already uses.

	Walks the table rather than keeping a reverse index. There are at most a
	dozen specials alive on the whole server (the sum of every kind's maxAlive)
	and this runs on a quarter-second scan, so an index would be a second thing
	to keep correct in exchange for nothing measurable.
]]
function Support.claimBias(model: Model, player: Player): number
	local now = os.clock()
	for other, entry in claims do
		if other == model then
			continue
		end
		if entry.player ~= player then
			continue
		end
		--[[ A dead or despawned claimant releases its claim here rather than in a
		     death handler, so there is no path that leaks one. ]]
		if now >= entry.until_ or not other.Parent then
			claims[other] = nil
			continue
		end
		return CLAIM_BIAS
	end
	return 1
end

--[[
	How much BETTER a target somebody is because they cannot see.

	A biled survivor's screen is covered. They cannot see a Hunter crouch, they
	cannot see a Charger's lane, they cannot see which direction a tongue came
	from — every tell this whole roster is built around telegraphing is, for
	those few seconds, not being received. That is the best moment in the round
	to commit, and until now no special knew it existed: the Boomer covered
	somebody and the rest of the roster carried on picking whoever was closest.

	Wiring it up is what turns the Boomer from a creature with one trick into the
	setup for everything else. It is the only real coordination the infected have
	and it costs one attribute read.

	Returned as a multiplier on a distance-style score, so it composes with
	isolation and with claimBias in the same expression: less than 1, meaning
	"treat them as nearer than they are".
]]
local BLIND_BIAS = 0.55

function Support.blindBias(survivors: any, player: Player): number
	if typeof(survivors.isBiled) == "function" and survivors:isBiled(player) then
		return BLIND_BIAS
	end
	return 1
end

--[[
	How alone a survivor is: the distance to their nearest teammate, capped.

	The single most useful thing a special can know, and it was written out
	longhand inside the Hunter and nowhere else. A survivor sixty studs from
	anybody is the one a pounce, a ride or a tongue actually takes out of the
	fight, because nobody is close enough to answer it; a survivor standing in
	the middle of their team is three seconds of pin and a free special kill.

	Capped rather than unbounded so that "very alone" and "on another map" score
	the same — past the cap the distinction stops meaning anything and an
	uncapped value would let one straggler across the level outweigh every other
	consideration in the scoring.
]]
function Support.isolationOf(candidates: { Player }, subject: Player, position: Vector3, cap: number): number
	local nearest = cap
	for _, other in candidates do
		if other == subject then
			continue
		end
		local otherCharacter = other.Character
		local otherRoot = if otherCharacter then RigUtil.getRoot(otherCharacter) else nil
		if otherRoot then
			nearest = math.min(nearest, (otherRoot.Position - position).Magnitude)
		end
	end
	return nearest
end

--[[ How many survivors are within `radius` of a point. What a Boomer wants
     (bile the cluster) and what a Charger wants (a lane through it) are the
     same question asked from two places. ]]
function Support.crowdAround(candidates: { Player }, position: Vector3, radius: number): number
	local count = 0
	for _, other in candidates do
		local otherCharacter = other.Character
		local otherRoot = if otherCharacter then RigUtil.getRoot(otherCharacter) else nil
		if otherRoot and (otherRoot.Position - position).Magnitude <= radius then
			count += 1
		end
	end
	return count
end

-- ── elite bodies ────────────────────────────────────────────────────────────

--[[
	The per-SPAWN modifier this body carries, or nil for an ordinary one.

	InfectedService writes InfectedConfig.EliteTiers's id onto the model at spawn
	and scales the Humanoid's health from it there. Everything else the modifier
	touches has to be asked for, because a special's scripted attacks do not go
	through the brain's claw: a Tank's swing and its rock both read
	`definition.attack.damage` straight off the config, so an Apex Tank with a
	1.35 damage multiplier would have hit for exactly as much as an ordinary one
	and the multiplier would have been a number in a table that did nothing.

	Read off the model rather than threaded through, for the same reason the
	Common tiers are: one source, and the two halves cannot disagree about which
	body this is.
]]
function Support.eliteOf(model: Model): any?
	return InfectedConfig.elite(model:GetAttribute(Attributes.Infected.Elite) :: string?)
end

function Support.scaledDamage(model: Model, base: number): number
	local elite = Support.eliteOf(model)
	return if elite then base * elite.damage else base
end

function Support.scaledSpeed(model: Model, base: number): number
	local elite = Support.eliteOf(model)
	return if elite then base * elite.speed else base
end

-- ── survivors ───────────────────────────────────────────────────────────────

function Support.rootOf(player: Player?): (Model?, BasePart?)
	if not player then
		return nil, nil
	end
	local character = player.Character
	if not character or not character.Parent then
		return nil, nil
	end
	return character, RigUtil.getRoot(character)
end

--[[ True while SurvivorService still names this model as the pin's owner.

     A shove clears a pin through SurvivorService rather than through the special
     holding it, so polling is how a pinning special learns it has been answered
     — and polling rather than being told is deliberate. The counter must never
     depend on the special agreeing to let go. ]]
function Support.stillPinnedBy(survivors: any, player: Player, model: Model): boolean
	if typeof(survivors.getPinnedBy) == "function" then
		return survivors:getPinnedBy(player) == model
	end
	return Attributes.get(player, Attributes.Player.PinnedBy, "") ~= ""
end

--[[ Damage dealt BY a special, as a special. The damage type is what separates a
     pounce from a bullet everywhere downstream — friendly fire rules, gore
     scoring, the hitmarker — so it is not a field a caller gets to choose. ]]
function Support.damage(model: Model, character: Model, victimRoot: BasePart, origin: Vector3, amount: number)
	local damageService: any = Registry.find("DamageService")
	if not damageService then
		return
	end

	local delta = victimRoot.Position - origin
	local distance = delta.Magnitude
	local direction = if distance > 0.05 then delta.Unit else Vector3.yAxis

	damageService:applyDamage(
		character,
		amount,
		Types.newDamageContext({
			attackerModel = model,
			damageType = Enums.DamageType.Special,
			region = Enums.HitRegion.Torso,
			hitPosition = victimRoot.Position,
			hitNormal = -direction,
			direction = direction,
			distance = distance,
		})
	)
end

-- ── the world ───────────────────────────────────────────────────────────────

--[[ Whether a leap from `from` to `to` has room to happen.

     Two rays, not one: straight up out of the crouch, then across from the
     raised point to the target's chest. A single flat ray from a crouching body
     hits the lip of whatever it is standing behind, and a Hunter that refuses to
     pounce over a car is a Hunter that never pounces.

     `ignore` slot 2 is borrowed for the target and handed back, so the caller's
     list keeps whatever it had.

     `collisionGroup` is the leaping body's, passed on to both rays: the arc is
     where that body is about to fly, and a shot-out window that keeps bodies
     out is open to a Default ray. See RaycastUtil.hasLineOfSight. ]]
function Support.hasClearArc(
	ignore: { Instance },
	from: Vector3,
	to: Vector3,
	targetCharacter: Model,
	clearance: number,
	collisionGroup: string?
): boolean
	ignore[2] = targetCharacter
	local raised = from + Vector3.new(0, clearance, 0)
	local clear = RaycastUtil.hasLineOfSight(from, raised, ignore, collisionGroup)
		and RaycastUtil.hasLineOfSight(raised, to, ignore, collisionGroup)
	ignore[2] = nil
	return clear
end

--[[
	── A LEAP THAT LANDS ───────────────────────────────────────────────────────
	The Hunter and the Jockey used to jump as high as they can, straight at where somebody stood. The
	flight took the better part of a second whatever the distance, and whoever simply went on walking
	was thirteen studs further by then: in whole rounds one Hunter's leap in six landed, and no
	Jockey's ever did. So a leap has the time its distance needs and no more, which makes a short one
	low, it is aimed where they will be, and in the air it bends after them a little.

	A little: turned round in the last moment, or stepped aside, it still goes past. That is the dodge.
]]

-- Where somebody will be in so many seconds, going on as they go now, or only for a `share` of it.
function Support.aheadOf(targetRoot: BasePart, seconds: number, share: number): Vector3
	local velocity = targetRoot.AssemblyLinearVelocity
	return targetRoot.Position + Vector3.new(velocity.X, 0, velocity.Z) * seconds * share
end

-- How long a leap over this distance takes at `speed`, never under `least` nor over `most`.
function Support.flightOver(from: Vector3, to: Vector3, speed: number, least: number, most: number): number
	local delta = to - from
	return math.clamp(Vector3.new(delta.X, 0, delta.Z).Magnitude / speed, least, most)
end

-- How far over its start such a leap goes: what the arc is asked for before it, too.
function Support.apexOf(seconds: number): number
	return Workspace.Gravity * seconds * seconds / 8
end

--[[ Throws a body so that it is at `at` after `seconds`, and returns the way it goes over the ground, for
     bendLeap. The Humanoid's own jump would put its full power in place of the climb given here. ]]
function Support.leap(humanoid: Humanoid?, root: BasePart, at: Vector3, seconds: number): Vector3
	local delta = at - root.Position
	local over = Vector3.new(delta.X, 0, delta.Z) / seconds
	local climb = math.max(delta.Y / seconds + Workspace.Gravity * seconds / 2, 12)
	if humanoid then
		humanoid.JumpPower = climb
	end
	root.AssemblyLinearVelocity = over + Vector3.new(0, climb, 0)
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end
	return over
end

--[[ One step of the flight. `over` is the way it goes, `left` the seconds until it comes down, `bend` how many studs a
     second it may change that way by in a second. Written each step, because a Humanoid in the air with nowhere to walk
     to brakes. Returns the new way. ]]
function Support.bendLeap(
	root: BasePart,
	targetRoot: BasePart?,
	over: Vector3,
	left: number,
	bend: number,
	dt: number
): Vector3
	if targetRoot and left > 0.05 then
		local delta = targetRoot.Position - root.Position
		local change = Vector3.new(delta.X, 0, delta.Z) / left - over
		local most = bend * dt
		over += if change.Magnitude > most then change.Unit * most else change
	end
	-- Something has stopped it: pushed on against a wall it would hang there instead of falling.
	local goes = root.AssemblyLinearVelocity
	if Vector3.new(goes.X, 0, goes.Z).Magnitude >= over.Magnitude * 0.25 then
		root.AssemblyLinearVelocity = Vector3.new(over.X, goes.Y, over.Z)
	end
	return over
end

--[[
	── ROOM TO LEAP ────────────────────────────────────────────────────────────
	Ready to leap and too near to somebody for it: it goes back, looking at them, until it has its
	distance (InfectedConfig.Near says why). It never backs into a wall or off an edge. Out of room,
	stopped by whatever stands behind it, or out of time, it goes for them from where it is. With no
	room to begin with it claws on until the time is over: a body that only stood there would be shot
	for nothing.

	A special owns a Room, asks makeRoom at every step of its stalk in which it could leap but for the
	distance, and calls keepRoom after each. That gives the body back whenever nobody asked.
]]
local NEAR = InfectedConfig.Near
local ROOM_LOOK = 0.15 -- seconds between two looks at what is behind it
local ROOM_STEP = 6 -- studs it looks ahead of itself, backwards
local ROOM_LEAST = 1.5 -- less room than this is none
local ROOM_DROP = 4 -- a floor this much lower is an edge
local ROOM_FANS = { 0, 35, -35, 70, -70 } -- degrees off straight back
local ROOM_EYES = math.cos(math.rad(5)) -- it turns to them once it is this far off
local CONTROLLER_ATTRIBUTE = "FL_Controller" -- VersusService writes it on a body a player drives

export type Room = {
	near: number, -- seconds it has been ready and too near
	claws: number, -- and those in which it only claws yet
	backing: boolean,
	corner: boolean, -- there was no way back when it looked
	asked: boolean,
	nextLook: number,
	at: Vector3, -- where it was at the last look, and how many looks it has not come from there
	stuck: number,
	side: number,
	probe: RaycastParams?,
	folder: Instance?,
}

function Support.newRoom(): Room
	return {
		near = 0,
		claws = 0,
		backing = false,
		corner = false,
		asked = false,
		nextLook = 0,
		at = Vector3.zero,
		stuck = 0,
		side = 1,
		probe = nil,
		folder = nil,
	}
end

-- Where it can go back to, or nil.
local function wayBack(model: Model, room: Room, root: BasePart, away: Vector3): Vector3?
	local probe = room.probe
	if not probe then
		probe = RaycastParams.new()
		probe.FilterType = Enum.RaycastFilterType.Exclude
		probe.IgnoreWater = true
		probe.RespectCanCollide = true
		probe.CollisionGroup = "Infected" -- a shot-out window stops it, as it stops the leap
		room.probe = probe
	end
	-- Other infected are no wall.
	if room.folder ~= model.Parent then
		room.folder = model.Parent
		probe.FilterDescendantsInstances = { model.Parent :: Instance }
	end

	local origin, body = root.Position, root.Size.Z / 2 + 1
	local best, bestFree = nil, ROOM_LEAST
	for _, degrees in ROOM_FANS do
		local heading = CFrame.Angles(0, math.rad(degrees * room.side), 0):VectorToWorldSpace(away)
		local free = ROOM_STEP
		for _, up in { 0, -1.8 } do
			local hit = Workspace:Raycast(origin + Vector3.new(0, up, 0), heading * (ROOM_STEP + body), probe)
			if hit then
				free = math.min(free, hit.Distance - body)
			end
		end
		if free <= bestFree then
			continue
		end
		local solid = true
		for _, share in { 0.5, 1 } do
			local over = origin + heading * free * share
			if not Workspace:Raycast(over, Vector3.new(0, -(3 + ROOM_DROP), 0), probe) then
				solid = false
			end
		end
		if solid then
			best, bestFree = origin + heading * free, free
			if free >= ROOM_STEP then
				-- The same way round the next time: from one to the other it would only sway.
				room.side *= if degrees < 0 then -1 else 1
				break
			end
		end
	end
	return best
end

local function giveBack(model: Model, brain: any, room: Room)
	room.backing = false
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	--[[ The speed the brain believes in, and not the one it had before: that was a claw's when the step back cut one
	     short, or CRYO BLAST has come or gone since, and the brain writes a speed only when it changes its mind. ]]
	if humanoid then
		humanoid.WalkSpeed = brain.speed
	end
	Support.resumeBrain(brain)
end

--[[ One step of it, `least` being the distance it needs and `distance` the one it has. True when it
     may go for them now, from wherever it is. ]]
function Support.makeRoom(
	model: Model,
	brain: any,
	room: Room,
	root: BasePart,
	targetRoot: BasePart,
	distance: number,
	least: number,
	speed: number,
	dt: number
): boolean
	if model:GetAttribute(CONTROLLER_ATTRIBUTE) ~= nil then
		-- Whoever plays it goes back themselves, or does not.
		Support.deny(brain, "Near")
		return false
	end
	if
		not NEAR.Enabled
		or not brain
		or typeof(brain.moveTo) ~= "function"
		or brain.lurePosition ~= nil -- a pipe bomb has it
		or Support.isStaggered(brain)
	then
		return false
	end
	room.asked = true
	if not room.backing then
		local director = Registry.find("DirectorService")
		room.claws += dt
		if room.claws < (if director and director:isAlone() then NEAR.Alone else NEAR.Claws) then
			return false
		end
	end
	room.near += dt
	if room.near >= NEAR.Most or (room.backing and distance >= least + NEAR.Past) then
		return true
	end
	if room.corner then
		return false
	end

	local delta = root.Position - targetRoot.Position
	local away = Vector3.new(delta.X, 0, delta.Z)
	away = if away.Magnitude > 0.1 then away.Unit else -root.CFrame.LookVector
	room.nextLook -= dt
	if room.nextLook <= 0 then
		room.nextLook = ROOM_LOOK
		room.stuck = if room.backing and (root.Position - room.at).Magnitude < 0.4 then room.stuck + 1 else 0
		room.at = root.Position
		local to = if room.stuck < 3 then wayBack(model, room, root, away) else nil
		if not to then
			room.corner = true
			-- It has come some of the way: that is where it goes from.
			return room.backing
		end
		if not room.backing then
			room.backing = true
			Support.pauseBrain(brain)
			Support.act(brain, "back")
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.WalkSpeed = Support.scaledSpeed(model, speed * NEAR.Pace) * (brain.chillScale or 1)
			end
		end
		brain:moveTo(to)
	end
	if room.backing and root.CFrame.LookVector:Dot(-away) < ROOM_EYES then
		Support.faceTowards(brain, root, targetRoot.Position, dt)
	end
	return false
end

--[[ After every step of a stalk. `stalking` is false once it has gone over to something else, which
     has the body then. ]]
function Support.keepRoom(model: Model, brain: any, room: Room, stalking: boolean, dt: number)
	if not stalking then
		room.near, room.claws, room.backing, room.corner = 0, 0, false, false
	elseif not room.asked then
		if room.backing then
			giveBack(model, brain, room)
		end
		room.near = math.max(room.near - dt, 0)
		room.claws = math.max(room.claws - dt, 0)
		room.corner = room.corner and room.near > 0
	end
	room.asked = false
end

--[[
	Throws a survivor, and gives them back.

	Ownership has to move to the server for the velocity to survive the victim's
	own simulation, and back again straight after — a character left
	server-simulated feels laggy to the person playing it, so the handback is not
	optional and is why this is a function rather than two lines at each call
	site. Kept short for the same reason.

	Two bosses do this and used to do it twice, differing only in which of them
	remembered to check that the part still existed before handing it back.
]]
function Support.launch(root: BasePart, velocity: Vector3, holdFor: number?)
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	root.AssemblyLinearVelocity = velocity
	local player = Players:GetPlayerFromCharacter(root.Parent)
	local watch = Registry.find("MoveWatch")
	if player and watch then
		watch:excuse(player, (holdFor or 0.8) + 1, "thrown by a special")
	end
	task.delay(holdFor or 0.8, function()
		if root.Parent then
			pcall(function()
				root:SetNetworkOwnershipAuto()
			end)
		end
	end)
end

--[[
	The floor under a point that has people standing on it, ignoring the people.

	For a special that puts something DANGEROUS on the ground — the Spitter's
	acid, the Bacteria Monster's colonies. Both used to search with only their
	own body excluded, and RaycastUtil.groundAt casts with RespectCanCollide off,
	so a search started over a survivor found that survivor's hat. The hazard
	was laid on somebody's head, floated there, and — because every hazard's
	damage band is measured up from the floor — hurt nobody.

	Ignores `source`, the whole infected folder (live bodies and corpses), and
	every survivor character. Returns what groundAt returns.
]]
function Support.groundUnderBodies(origin: Vector3, depth: number, source: Instance?): (Vector3?, Vector3?)
	local ignore: { Instance } = {}
	if source then
		table.insert(ignore, source)
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	local survivors: any = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getSurvivorCharacters) == "function" then
		local ok, characters = pcall(survivors.getSurvivorCharacters, survivors)
		if ok and typeof(characters) == "table" then
			for _, character in characters do
				table.insert(ignore, character)
			end
		end
	end
	local ground, normal = RaycastUtil.groundAt(origin, depth, ignore)
	return ground, normal
end

--[[ One positional cue, through AudioService so it obeys AudioConfig's voice
     limits. Specials own their own vocalisations because those are the game's
     early-warning system, and a cue that gets dropped by a budget is a warning
     that did not arrive.

     A row with a caption (AudioConfig's `captions`) sends that too, and only
     once the sound has really started: words for a cue the budget dropped would
     name something nobody can hear. The client draws them; see
     UI/SubtitleController's cue. ]]
function Support.playSound(key: string, part: BasePart)
	local audio: any = Registry.find("AudioService")
	if not audio or typeof(audio.play) ~= "function" then
		return
	end
	local playing = audio:play("Infected", key, part)
	local row = AudioConfig.Infected[key]
	if playing and row and row.caption then
		local reach = row.rollOffMax * AudioConfig.CaptionReach
		Remotes.fireInRange("InfectedCue", part.Position, reach, { key = key, position = part.Position })
	end
end

return Support
