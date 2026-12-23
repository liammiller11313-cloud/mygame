--!nonstrict
--[[
	InfectedAnimator — makes the horde walk instead of slide.

	Rigs arrive from the Toolbox with an `Animate` script, and PlaceholderFactory
	strips every script out of them before they enter the world, because a
	free-model rig with a `require(<id>)` in it runs with full server permissions.
	Stripping that script also removes the walk cycle, so the bodies moved around
	the map in a fixed T-pose. PlaceholderFactory now lifts the ids into an inert
	`FL_Animations` folder first; this plays them.

	Why not just put the Animate script back: Animate is a LocalScript-shaped
	thing designed for one player character, it re-reads Humanoid state every
	frame, and forty-six copies of it is forty-six scripts competing for the
	scheduler during exactly the moment the frame budget matters most. This drives
	every infected from InfectedService's single existing loop instead, and it
	picks a track by the ground the body covers, which is one subtraction per body.

	The whole thing degrades to silence: a rig with no ids animates nothing and
	warns once, rather than erroring per zombie per frame.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationCache = require(Shared.Util.AnimationCache)
local Attributes = require(Shared.Net.Attributes)
local AnimationConfig = require(Shared.Config.AnimationConfig)
local RigUtil = require(Shared.Util.RigUtil)
local InfectedConfig = require(Shared.Config.InfectedConfig)

local InfectedAnimator = {}
InfectedAnimator.__index = InfectedAnimator

local ANIMATION_FOLDER = "FL_Animations"

--[[
	Which harvested role to prefer for each state, in order.

	Roblox's own Animate names them "walk"/"run"/"idle", custom zombie rigs
	commonly use "Zombie"/"attack"/"death", and some packs only ship a single
	"walk". Each list falls through until something exists, so a rig with one
	animation still moves — it just moves the same way all the time, which reads
	far better than not moving at all.
]]
--[[
	Bucket names a rig might have used for each role, best first.

	── THESE ARE ALIASES, NOT SUBSTITUTES ──────────────────────────────────────
	Every name in a list has to be a clip that IS that role under a different
	name, or a genuinely equivalent gait. It must never be a different role
	borrowed to fill a gap, because filling a role here stops AnimationConfig
	from filling it — so a wrong-role clip does not merely look wrong, it locks
	out the correct one.

	`walk` used to end in "idle", and that is exactly the trap. A rig that
	shipped an idle and no recognisable walk got its IDLE played while walking:
	legs still, arms in the standing pose, sliding along the floor. And because
	the walk role was then filled, the game's own walk — a real walk — was never
	applied to it. One line, and it only hit the models that shipped an idle but
	no walk, which is why it looked like some Commons animating wrong at random.

	Walk and run may still borrow from each other. They are the same gait at
	different speeds, InfectedAnimator rate-matches playback to the body's real
	velocity, and the supplied R6 set uses one id for both.
]]
local ROLE_FALLBACK = {
	idle = { "idle", "stand", "zombieidle", "wait" },
	walk = { "walk", "walkanim", "zombie", "run" },
	run = { "run", "runanim", "sprint", "walk", "zombie" },
	attack = { "attack", "swipe", "slash", "toolslash", "punch" },
	death = { "death", "die", "dead" },
	--[[ Airborne and climbing. Reached from the humanoid's own state rather than
	     from its speed, because a body falling off a catwalk has plenty of speed
	     and none of it is walking. A rig without these keeps whatever ground
	     state it was in, which is the old behaviour. ]]
	jump = { "jump", "jumpanim" },
	fall = { "fall", "freefall", "falling" },
	climb = { "climb", "climbanim" },
}

--[[ Humanoid states that are not "on the ground moving", and the role each one
     wants. Checked before speed, since speed cannot tell them apart. ]]
local STATE_ROLE: { [Enum.HumanoidStateType]: string } = {
	[Enum.HumanoidStateType.Freefall] = "fall",
	[Enum.HumanoidStateType.Jumping] = "jump",
	[Enum.HumanoidStateType.Climbing] = "climb",
}

-- Speed at which a body is considered to be moving at all, and the speed above
-- which it switches from the walk cycle to the run cycle. Read from the rig's
-- own configured speeds rather than a constant, so a sprinting Common and a
-- lumbering Tank each cross the line at the right moment for their own gait.
local MOVING_EPSILON = 0.1
--[[ Vertical speed above which a body is genuinely leaving the ground. Low
     enough that a real fall registers on its first frame, high enough that the
     jitter of a Humanoid standing on a slope does not. See the airborne branch
     in update. ]]
local AIRBORNE_SPEED = 3
-- And how long it still counts as off the ground after that: at the top of a leap it is
-- neither rising nor falling, and for those few frames its legs would run.
local AIRBORNE_LASTS = 0.12
local RUN_FRACTION = 0.62

--[[
	── THE LEGS FOLLOW THE GROUND, NOT THE ORDER ───────────────────────────────
	The gait used to come from what the body had been TOLD: MoveDirection times
	WalkSpeed. A body pressed against whoever it was clawing has been told to run, so
	it ran on the spot; one that a shove or a script moved had been told nothing, so
	it slid along standing. And orders come and go several times a second behind a
	player who strolls, and each change started the step from its first frame.

	So how fast the legs go is measured: how far the root came since the last tick.
	Which of the two gaits it is still comes from the order, because a runner that
	slows for a claw is not suddenly a walker.
]]
-- Studs a second that start the legs, and below which they stop. Apart, or a body that
-- only just moves would start and stop its step at every tick.
local STEP_FROM = 2
local STEP_UNTIL = 1.5
-- Seconds of that before the legs stop: a stop between two orders is not a stand.
local STAND_AFTER = 0.35
-- Seconds the order has to ask for the other gait before the legs change to it.
local GAIT_HOLD = 0.5
-- The measuring is smoothed over this long, and never believes a body that was moved by
-- a script in one go: nothing walks at this many times its run.
local GROUND_SMOOTH = 0.1
local GROUND_MOST = 2.5
-- A new order is taken at its word this long, so the legs start with the body and not
-- a moment after it. Only if the last one had lasted, because orders that come and go
-- say nothing.
local ORDER_BELIEVED = 0.25
local ORDER_LASTED = 0.4

--[[ How far a gait's playback rate has to move before it is worth telling every
     client about. See setState. A hundredth of a stride is invisible in a walk
     cycle and comfortably above the frame-to-frame jitter in MoveDirection. ]]
local RATE_EPSILON = 0.01
--[[ And by how much of itself, and how often at most. The measured ground is less even
     than the order was, and a step a twentieth too quick cannot be seen. ]]
local RATE_SHARE = 0.05
local RATE_INTERVAL = 0.15

--[[ What playDeath reports when the clip's own Length is not available yet. Long
     enough to read as a collapse, short enough that a body whose animation never
     loaded is not left standing while the game waits on it. ]]
local DEATH_FALLBACK_LENGTH = 0.8

--[[
	How long after a body loads before its ids are re-checked against the cache.

	AnimationCache.preload is spawned, so PreloadAsync has NOT returned by the
	time a body finishes loading its tracks — hasFailed answers "not known to
	have failed", which is indistinguishable from "fine", and the check at load
	time was therefore almost never true for the FIRST body of a kind. That body
	is the one that kicks the fetch off.

	Two seconds is comfortably past a fetch that is going to resolve and short
	enough that a body carrying dead tracks is not dead for long.
]]
local PRELOAD_GRACE = 2

--[[
	How often a body re-asserts the gait it is already playing.

	AnimationTrack:Play() replicates as an EVENT, at the instant it is called. A
	client that begins observing a body AFTERWARDS never receives it — there is no
	retroactive "this track is playing" for a peer that was not listening.

	For a body that keeps changing gait this never matters: walk, run and idle
	trade places constantly, each swap fires a fresh Play, and any client catches
	up within a second. For a body that is STANDING STILL it matters completely.
	Its setState calls all no-op on `self.current == key`, so the one Play it ever
	makes is the one at the moment it stopped — and every client that arrives
	later sees an Animator with nothing playing on it, forever.

	That is why every single body the client's fallback reported was in the idle
	state, across two builds, and never once in walk or run. It was not a rig
	fault, a clip fault or an asset fault; it was the one gait that never repeats
	itself.

	Three seconds is short enough that a player walking up to a stationary zombie
	sees it animate almost immediately, and long enough that re-asserting costs
	nothing measurable: it is one Play call per stationary body per three seconds.
	A looping clip restarted at its own loop point is not visible.
]]
local GAIT_REASSERT = 3

--[[ A body's scale, from its kind. Falls back to 1 for a kind with no
     definition, which is the same thing the old fixed divisor assumed. ]]
local function bodyScaleOf(kind: string): number
	local definition = InfectedConfig.get(kind)
	local scale = definition and definition.scale
	return if typeof(scale) == "number" and scale > 0 then scale else 1
end

--[[ The roles whose playback rate follows the body's speed. See setState. ]]
local RATE_MATCHED: { [string]: boolean } = {
	walk = true,
	run = true,
}

--[[ An idle has no stride to match, so it is not rate-matched — but a big body
     still should not breathe at a small body's tempo. A pendulum's period goes
     with the square root of its length, which is why this is sqrt and not the
     scale itself: a 2.35x Tank idles at 0.65x, not 0.43x. ]]
local IDLE_WEIGHTED: { [string]: boolean } = {
	idle = true,
}

local FADE = 0.18
-- The step into the fall. See playDeath.
local DEATH_FADE = 0.12

--[[ One generator for the whole module. Each body draws its idle variant from
     it at spawn, so the choice differs per zombie without every zombie paying
     for its own Random. ]]
local random = Random.new()

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[InfectedAnimator] " .. message)
end

--[[
	Publishes whether this body has anything that can actually drive it.

	The client's procedural poser reads it. That controller cannot work the answer
	out for itself: from where it stands a track that moves nothing is
	indistinguishable from one that works, because both report IsPlaying — and
	every way a rig can be broken produces exactly the first. It stood down for
	precisely the bodies that needed it, and they slid around animated by neither.

	Here the answer is simply known. This module loaded the tracks, and dropFailed
	is the thing that throws the dead ones away.
]]
local function publishAnimated(model: Model, animated: boolean)
	model:SetAttribute(Attributes.Infected.Animated, animated)
end

--[[ Loads one track per role. Tracks are loaded ONCE at spawn: Animator:LoadAnimation
     yields on first use for an id the client has never seen, and doing that lazily
     in the middle of a horde is a frame spike per new zombie. ]]
function InfectedAnimator.new(model: Model, kind: string)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		publishAnimated(model, false)
		return nil
	end
	--[[
		A Humanoid with no Animator used to end this function, silently, and with
		it every clip the body was ever going to play.

		That is not a rare shape. Roblox creates an Animator for a PLAYER'S
		character; a model somebody assembled in Studio and dragged into
		ReplicatedStorage has one only if whatever it was built from happened to
		ship with it, and the obvious way to build a zombie — copy a rig, rename
		the parts, delete the scripts — routinely loses it. The body then spawned,
		walked, attacked and died without a single track ever loading, and nothing
		anywhere said so.

		So it is created instead. An Animator is an empty object with no
		configuration and no cost; making one is the entire fix, and it belongs
		here rather than in a warning telling somebody to go and add one by hand
		to thirty-five models.
	]]
	local variant = tostring(model:GetAttribute("FL_Variant") or model.Name)
	local existing = humanoid:FindFirstChildOfClass("Animator")
	local animator: Animator
	if existing then
		animator = existing
	else
		animator = Instance.new("Animator")
		animator.Parent = humanoid
		--[[
			SAID OUT LOUD, and that matters more than the repair.

			This was silent, on the reasoning that making the object IS the fix and
			nobody should have to be told. That reasoning cost a long hunt. A body
			with no Animator loaded no tracks, so nothing warned about a bad id, a
			wrong rig, or an empty set — and the client's procedural poser picked it
			up and shambled it, complete with its per-body drag. From the outside
			that is a zombie animating slightly wrong, which is indistinguishable
			from a zombie whose clips are slightly wrong, and it sent every
			diagnostic looking at the clips.

			So it reports. A rig missing this is a rig missing it in Studio too,
			where it is one object and it stays fixed.
		]]
		warnOnce(
			"noanimator:" .. variant,
			string.format(
				"%s variant %q had no Animator under its Humanoid, so it could not play a single "
					.. "clip and the client's procedural poser was driving it — which looks like a "
					.. "zombie that shambles and drags rather than like a broken one. One was "
					.. "created at spawn. Add an Animator to the model in Studio to fix it there.",
				kind,
				variant
			)
		)
	end

	--[[ No longer fatal. A rig with no harvested folder can still be animated
	     from AnimationConfig, and if that produces nothing either the client's
	     procedural poser picks it up. Absence here is a fallback, not a failure. ]]
	local store = model:FindFirstChild(ANIMATION_FOLDER)

	local self = setmetatable({
		model = model,
		kind = kind,
		--[[ Resolved once at spawn rather than looked up per state change: this is
		     read on every gait switch of every body in the round, and a body's
		     scale cannot change once it is this kind. ]]
		bodyScale = bodyScaleOf(kind),
		humanoid = humanoid,
		--[[ For one question only: is this body ACTUALLY leaving the ground. See
		     the airborne branch in update — the Humanoid's own state machine
		     cannot be trusted to answer it. ]]
		root = RigUtil.getRoot(model),
		tracks = {},
		--[[ role -> the AnimationId the track was loaded from. Only ever read by
		     dropFailed, which needs to ask the cache about an id it no longer
		     has the Animation instance for. ]]
		trackIds = {},
		--[[ When to re-ask the cache whether these ids are actually usable.
		     ONCE, shortly after spawn. See dropFailed for why it cannot be
		     answered at load time. ]]
		validateAt = os.clock() + PRELOAD_GRACE,
		current = "",
		--[[ When the current gait was last announced to the world. See
		     GAIT_REASSERT: a body that never changes gait never re-announces, and
		     a client that arrives after the one announcement never hears it. ]]
		assertedAt = 0,
		--[[ The playback rate last sent. See setState: this is what stops a
		     rate-matched gait replicating a new speed to every client on every
		     frame of every body in the near band. ]]
		rate = -1,
		rateAt = 0, -- when it may be sent again
		-- Set once, by playDeath, and never cleared: a body only dies once.
		dying = false,

		-- The legs. See update.
		lastAt = nil :: Vector3?,
		ground = 0, -- studs a second the body really covers
		stoodFor = 0,
		otherFor = 0, -- how long the order has asked for the other gait
		order = 0, -- studs a second it was last told to go
		orderAt = 0,
		believeUntil = 0,
		airborneUntil = 0,
	}, InfectedAnimator)

	--[[ Loads one Animation instance and keeps the track. Shared by both sources
	     so priority and looping are decided once: an attack or a death is an
	     Action played over the top of whatever is moving, everything else is
	     Movement and loops. ]]
	local function adopt(role: string, animation: Animation): boolean
		local ok, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not ok or not track then
			return false
		end
		--[[ The id behind the track, kept so a fetch that resolves as FAILED
		     later can find the track it poisoned. See dropFailed. ]]
		self.trackIds[role] = animation.AnimationId
		track.Priority = if role == "attack" or role == "death"
			then Enum.AnimationPriority.Action
			else Enum.AnimationPriority.Movement
		track.Looped = role ~= "attack" and role ~= "death"
		self.tracks[role] = track
		return true
	end

	-- ── 1. what the rig brought with it ─────────────────────────────────────
	if store then
		for role, candidates in ROLE_FALLBACK do
			for _, name in candidates do
				local bucket = store:FindFirstChild(name)
				local animation = bucket and bucket:FindFirstChildOfClass("Animation")
				if animation and adopt(role, animation) then
					--[[ Warmed even though the instance is the rig's own and
					     outlives the load. Keeping the instance is only half the
					     problem: a track whose asset has not arrived plays
					     nothing either way, and this is the first spawn of this
					     rig, so nothing has fetched it yet. ]]
					AnimationCache.preload({ animation.AnimationId })
					break
				end
			end
		end
	end

	--[[ ── 2. what this game supplies ────────────────────────────────────────

	     Only for roles the rig did not already fill, so a model that shipped its
	     own walk keeps it — it knows its own proportions better than a generic
	     package does.

	     The rig check is the important part. A Roblox animation addresses NAMED
	     joints, so an R6 clip on an R15 rig loads, reports itself as playing, and
	     moves nothing — and because InfectedPoseController stands down for any
	     body with tracks playing, the result is a rig animated by neither. That
	     is a T-pose that looks exactly like the bug this all exists to fix. ]]
	local rig = AnimationConfig.rigOf(model)
	local set = AnimationConfig.forInfected(kind, rig)

	if not set then
		--[[ Per VARIANT, not per kind. rigOf is asked per MODEL, so two Commons out
		     of thirty-five can disagree about their own build — and keyed by kind
		     the second one is silenced by the first, which is how a single bad
		     model hides behind thirty-four good ones. ]]
		warnOnce(
			string.format("norig:%s", variant),
			string.format(
				"%s variant %q is an %s rig and AnimationConfig has no set that addresses those "
					.. "joint names. The client's procedural poser will drive it instead. Add an "
					.. "entry under AnimationConfig.ByRig to give it real clips.",
				kind,
				variant,
				rig
			)
		)
	else
		for role, ids in set :: any do
			if role == "rig" or self.tracks[role] or typeof(ids) ~= "table" then
				continue
			end
			--[[ One id per body, chosen at spawn and kept. Two Commons in the
			     same doorway get different idles, which costs nothing and is most
			     of what stops a crowd reading as one animation. ]]
			local id = ids[random:NextInteger(1, #ids)]

			--[[
				From the cache, and NOT destroyed afterwards.

				This used to build an Animation, load it, and destroy it on the
				next line. A track resolves its asset fetch through the instance
				it was given, so destroying it left the track pointing at nothing
				— which works when the id happened to already be cached and
				silently never plays when it was not. That was the whole of
				"sometimes my animations do not load".

				AnimationCache keeps one instance per id for the life of the
				server and preloads it. See its header.
			]]
			--[[ Already known bad from an earlier body of this kind. Skipped
			     rather than adopted-then-warned, so the SECOND zombie onward
			     never carries a dead track at all and the role stays open for
			     something that works. ]]
			if AnimationCache.hasFailed(id) then
				continue
			end

			local animation = AnimationCache.get(id)
			if not animation then
				warnOnce(
					"badid:" .. tostring(id),
					string.format("%s is not a usable animation id (%s/%s)", tostring(id), kind, role)
				)
			elseif not adopt(role, animation) then
				--[[ Keyed by VARIANT, unlike the two id-keyed warnings either side
				     of it. This is the failure branch of a pcall around THIS body's
				     Animator:LoadAnimation, so it is a fact about the body rather
				     than about the asset — and every R6 Common draws the same id, so
				     keying it by id silences the second rig that cannot load it. ]]
				warnOnce(
					"refused:" .. variant,
					string.format(
						"the Animator on %s variant %q refused animation %d for role %q",
						kind,
						variant,
						id,
						role
					)
				)
			elseif AnimationCache.hasFailed(id) then
				--[[ LoadAnimation does not throw for an id that does not exist or
				     is not owned by this place — it hands back an ordinary track
				     that never plays. The cache's preload is what actually knows,
				     and it says so by id rather than leaving a silent rig. ]]
				warnOnce(
					"unfetchable:" .. tostring(id),
					string.format(
						"animation %d loaded but its asset could not be fetched, so %s/%s will not "
							.. "move. Roblox only plays animations owned by this place's creator or "
							.. "by Roblox itself.",
						id,
						kind,
						role
					)
				)
			end
		end
	end

	--[[ ONE track where walk and run are one clip, which is what the R6 set and every
	     rig with a single gait have. Two tracks of it started over from the first frame
	     at every change between them; one only changes its speed. ]]
	local walk, run = self.tracks.walk, self.tracks.run
	if walk and run and self.trackIds.walk == self.trackIds.run then
		run:Destroy()
		self.tracks.run = walk
	end

	if next(self.tracks) == nil then
		--[[ Per variant, and it names the rig, because this is the message that
		     ends a search: a body here is one the poser shambles and drags, which
		     from the outside looks like a zombie whose clips are slightly wrong
		     rather than one with no clips at all. ]]
		warnOnce(
			"empty:" .. variant,
			string.format(
				"%s variant %q (%s) has no usable animations from its rig or from AnimationConfig "
					.. "— the client's procedural poser will drive it, which reads as a body that "
					.. "shambles and drags rather than as a body that is broken",
				kind,
				variant,
				rig
			)
		)
		publishAnimated(model, false)
		return nil
	end

	publishAnimated(model, true)
	return self
end

--[[ Switches the looping track, matching playback rate to the body's real speed
     so a fast zombie does not appear to skate. Called from the shared brain tick;
     it does nothing at all when the state has not changed. ]]
function InfectedAnimator.setState(self, role: string, speed: number)
	--[[
		The role is RESOLVED first, and everything below keys off what was actually
		found rather than off what was asked for.

		The two were the same expression and it mattered. A body missing the
		requested role falls through to walk or idle, but `self.current` recorded
		the REQUESTED name — so on the next tick the comparison failed again, the
		stop loop (which also filtered on the requested name) stopped the very
		track about to be played, and the fallback restarted from t=0. Every tick.
		A body in that state stands twitching on the first frame of its walk
		instead of walking.

		It bites hardest right after dropFailed has thrown a role away, which is
		exactly when the body most needs the fallback to be steady.
	]]
	local key = if self.tracks[role]
		then role
		elseif self.tracks.walk then "walk"
		elseif self.tracks.idle then "idle"
		else nil
	if not key then
		return
	end
	local track = self.tracks[key]

	--[[ Only a GAIT is rate-matched. Walking and running are clips whose feet
	     have to keep up with the ground, and scaling them to the body's real
	     speed is what stops the moonwalk. Nothing else is: an idle, a fall or a
	     climb has no stride to match, and they arrive here with a speed of zero —
	     which the clamp would turn into half-rate playback, so a zombie would
	     drop off a catwalk in slow motion. ]]
	local rate = 1
	if RATE_MATCHED[role] then
		rate = AnimationConfig.gaitRate(speed, self.bodyScale)
	elseif IDLE_WEIGHTED[role] then
		rate = 1 / math.sqrt(self.bodyScale)
	end

	if self.current ~= key then
		-- By track and not by name: walk and run may be one and the same.
		local before = self.tracks[self.current]
		for _, other in self.tracks do
			if other ~= track and other.IsPlaying and other.Looped then
				other:Stop(FADE)
			end
		end
		if not track.IsPlaying then
			-- At its own speed from the first frame, not corrected a frame later.
			track:Play(FADE, 1, rate)
			self.rate = rate
			self.rateAt = os.clock() + RATE_INTERVAL
		elseif before ~= track then
			--[[ A different track carries its own speed, so the cached rate says
			     nothing about it. Forgetting this is how a body switching from run
			     to walk at a matching numeric rate keeps the run's playback speed. ]]
			self.rate = -1
		end
		self.current = key
		self.assertedAt = os.clock()
		--[[ Published on the change only, so this costs a handful of replicated
		     writes per body per second at worst. It is what lets the client's
		     fallback report say whether the server had started a clip at all —
		     see Attributes.Infected.Gait. ]]
		self.model:SetAttribute(Attributes.Infected.Gait, key)
	end

	--[[
		Only when it has actually moved.

		This runs from the brain tick, and a body inside the near band ticks EVERY
		FRAME. AdjustSpeed is not a local write: it replicates the track's speed to
		every client in the server. Calling it unconditionally meant a full horde
		pushed on the order of a thousand animation-speed updates a second over the
		wire to say nothing, which costs the server frame time and costs every
		client the bandwidth and the work of applying them.

		The margin is what makes it worth doing. The ground a body covers is never
		quite the same two ticks running, so an exact comparison would almost never
		match and this would be the same code with an extra branch. See RATE_SHARE.
	]]
	if self.rate >= 0 then
		local now = os.clock()
		if
			now < self.rateAt
			or math.abs(rate - self.rate) < math.max(self.rate * RATE_SHARE, RATE_EPSILON)
		then
			return
		end
		self.rateAt = now + RATE_INTERVAL
	end
	self.rate = rate
	track:AdjustSpeed(rate)
end

--[[
	Throws away tracks whose asset never arrived, ONCE, shortly after spawn.

	── WHY IT CANNOT BE ANSWERED AT LOAD TIME ──────────────────────────────────
	Animator:LoadAnimation does not throw for an id that does not exist, or that
	belongs to another creator. It hands back an ordinary AnimationTrack that
	reports IsPlaying and moves nothing. The only thing that really knows is
	PreloadAsync, and AnimationCache.preload is task.spawn'd — so when the FIRST
	body of a kind finishes loading its tracks the fetch has not returned yet and
	hasFailed answers "not known to have failed", which is indistinguishable from
	"fine". That body is the one that kicks the fetch off, so it is always the
	one that gets this wrong.

	── WHY A DEAD TRACK IS WORSE THAN NO TRACK ─────────────────────────────────
	The client's InfectedPoseController stands down for any body with tracks
	playing, on the reasoning that something better is already driving it. A body
	holding tracks that fetch-failed is therefore animated by the clip (which
	moves nothing) AND not animated by the poser (which stood down for it) — a
	rig that slides around the map in a T-pose, which is the exact failure the
	poser exists to prevent.

	Dropping them puts the body back under the poser. Not as good as the clip
	that was meant to play, much better than nothing, and the warning at load
	time already named the id so the real fix is still visible.

	This is what `validateAt` was always for. It was set at spawn and never read
	— four comments referred to this function and it did not exist — so a body
	whose ids failed kept them for its whole life.
]]
local function dropFailed(self)
	local dropped = false
	for role, id in self.trackIds do
		local track = self.tracks[role]
		--[[
			Two ways a track is dead, and the second one needs care.

			A REFUSED fetch is unambiguous: hasFailed is true only when PreloadAsync
			came back with a non-Success status, and "not asked yet" reads false, so
			nothing is thrown away for being slow.

			An EMPTY UPLOAD — published with no keyframes — fetches perfectly well
			and is zero seconds long. It plays, reports IsPlaying, moves nothing,
			and stands the poser down: the same failure, from the other direction.
			But Length is ALSO zero for a clip whose asset has not landed yet, and
			those two want opposite treatment. Testing length alone would destroy
			healthy tracks during the first seconds of a server — worst for the
			rig-harvested ids, whose fetch does not even START until the first body
			of that rig spawns, so the first body would be asked two seconds later
			whether its own cold fetch had finished.

			So length only counts once the fetch is known to have SUCCEEDED. Then a
			zero means the upload is empty and always will be.
		]]
		--[[
			ONLY a refused fetch. The zero-length branch is gone, and removing it is
			the point of this change.

			hasFailed is a fact about the ASSET and is server-wide: PreloadAsync
			came back with a non-Success status for that id, it is never coming,
			and every body of every kind is equally affected. Dropping on it is
			safe because it cannot single one body out.

			Length is a fact about THIS TRACK on THIS Animator, and it populates
			asynchronously per track. So a body whose track had not filled its
			Length in by the two-second check had that track STOPPED AND DESTROYED
			— permanently, because validateAt is disarmed on the same pass — while
			its neighbour, spawned a frame later or luckier with the scheduler,
			kept its own copy of the identical clip and walked normally.

			That is a per-BODY coin flip on a per-body property, which is exactly
			the shape of "some of the Commons use the fallback instead of my
			animation", and it was self-inflicted. The isLoaded gate I added was
			meant to prevent it and could not: isLoaded asks whether the ASSET
			arrived, which says nothing about whether THIS track has measured it.

			What the branch was written for — an empty upload, published with no
			keyframes — is real, and it is handled where it actually occurs.
			CarryVisualService measures the survivor hold pose and falls back on
			its own. No infected id in this game is zero-length, so here the branch
			protected against nothing and cost bodies their animation.

			A zero length is still worth SAYING, so it is reported below and not
			acted on.
		]]
		if not AnimationCache.hasFailed(id) then
			if track and track.Length <= 0 and AnimationCache.isLoaded(id) then
				warnOnce(
					"zerolength:" .. tostring(id),
					--[[ %s, not %d. The two diagnostics above format ids straight out of
					     AnimationConfig, which are numbers; this one iterates trackIds,
					     which holds Animation.AnimationId — the "rbxassetid://..." STRING —
					     and %d on that throws, turning the one warning that explains a
					     silent animation into an error at the moment it is needed. ]]
					string.format(
						"animation %s fetched but measures zero seconds on %s/%s. If that is an empty "
							.. "upload, open it in the Animation Editor, check the timeline actually has "
							.. "poses on it, and publish again. The track is being left alone rather "
							.. "than dropped, because a track that has simply not measured itself yet "
							.. "reads exactly the same.",
						tostring(id),
						self.kind,
						role
					)
				)
			end
			continue
		end
		if track then
			--[[ Stopped before it is forgotten. A track this module drops still
			     belongs to the Animator, and one left playing keeps the poser
			     standing down for a body nothing is driving — which is the whole
			     problem, not half of it. ]]
			if track.IsPlaying then
				track:Stop(0)
			end
			track:Destroy()
			-- Walk and run may be one track, and then it is gone from both.
			for other, held in self.tracks do
				if held == track then
					self.tracks[other] = nil
				end
			end
		end
		self.tracks[role] = nil
		self.trackIds[role] = nil
		dropped = true
	end

	if not dropped then
		return
	end
	--[[ The cached role and rate described tracks that no longer exist, so the
	     next setState has to be treated as a change rather than as a no-op. ]]
	self.current = ""
	self.rate = -1
	--[[ Loud, because a body silently losing its clips is the failure this whole
	     investigation has been about. Keyed by kind and role rather than by body:
	     the id is shared, so if it is genuinely dead it is dead for everyone and
	     one line says so. ]]
	warnOnce(
		"dropped:" .. self.kind,
		string.format(
			"%s lost animation track(s) whose asset Roblox refused to fetch — those bodies fall "
				.. "back to the client's procedural gait. Run studio-scripts/CheckAnimations to see "
				.. "which id and why; the usual cause is an animation uploaded under a different "
				.. "account from the one that owns this place.",
			self.kind
		)
	)

	--[[ And the client is told, because this is the moment a body that looked
	     animated stops being one. Without this the poser keeps standing down for
	     a rig whose tracks were just destroyed. ]]
	publishAnimated(self.model, next(self.tracks) ~= nil)
end

--[[ How fast the body really covers ground, whoever moves it: its own legs, a charge
     that carries it, a Versus player, or nothing at all against a wall. ]]
local function measureGround(self, runSpeed: number, dt: number)
	local root = self.root
	if not root or dt <= 0 then
		return
	end
	local at, last = root.Position, self.lastAt
	self.lastAt = at
	if not last then
		return
	end
	local covered = Vector3.new(at.X - last.X, 0, at.Z - last.Z).Magnitude / dt
	covered = math.min(covered, runSpeed * GROUND_MOST)
	self.ground += (covered - self.ground) * math.min(dt / GROUND_SMOOTH, 1)
end

--[[
	Reads the body and picks a state. This is the only thing the brain has to
	call; everything above is bookkeeping.

	`dt` is the time since the last call. `carried` says that a shove or somebody it rides
	is moving the body: it goes over the ground, and its feet have nothing to do with it.
]]
function InfectedAnimator.update(self, runSpeed: number, dt: number, carried: boolean)
	measureGround(self, runSpeed, dt)

	--[[ Once, a couple of seconds in, and then never again — see dropFailed. It
	     runs from here rather than on a timer because this is already the tick
	     every live body pays, and a body that never ticks has no animation to be
	     wrong about. ]]
	if self.validateAt > 0 and os.clock() >= self.validateAt then
		self.validateAt = 0
		dropFailed(self)
	end

	--[[ Not during a claw too. A swing plays at Action, over the Movement of the legs,
	     and held to their last order for the length of it they ran on under a body
	     that had stopped. ]]
	if self.dying then
		return
	end

	--[[
		RE-ANNOUNCE A GAIT THAT HAS GONE QUIET. See GAIT_REASSERT.

		Play() replicates as an event, so a client that starts watching a body
		after its last Play never learns that anything is playing. A body that
		keeps changing gait re-announces constantly and no client can miss it for
		long; a body standing still announces once, at the moment it stopped, and
		is silent from then on.

		Clearing `current` is all it takes: setState's own change test then treats
		the next call as a fresh one and plays the track again. Deliberately done
		here rather than inside setState, because setState is called several times
		a second per body and this must fire on a clock, not on a call count.
	]]
	--[[
		Clearing `current` is NOT enough, and the reason is worth stating: setState
		only calls Play on a track that is not already playing, and on the server
		this one is. It would clear the flag, decide nothing had to happen, and
		announce nothing. The re-announcement has to be an actual Play call.

		Restricted to IDLE deliberately. Every body the client's fallback has ever
		reported — across three builds and two dozen lines — was in the idle state,
		and never once in walk or run. A walking body stops, starts and claws, each
		of those fires a fresh Play, and a client that arrives in between starts the
		clip for itself from the gait it reads (InfectedPoseController's
		driveLocally). A stationary body announces once, when it stopped, and then
		never again.

		And only as the idle comes round to its first frame, where starting it again
		changes nothing. Anywhere else in it, chest and arms jump back to the
		beginning of a breath. Doing it to a walk cycle would be a visible stutter at
		any frame a client is a little ahead or behind, so it is not done.
	]]
	local idle = self.tracks.idle
	if
		self.current == "idle"
		and os.clock() - self.assertedAt > GAIT_REASSERT
		and (not idle or idle.Length <= 0 or idle.TimePosition < math.max(dt, 1 / 30) * 1.5)
	then
		self.assertedAt = os.clock()
		if idle then
			--[[ STOPPED FIRST, and that is the whole point of the pair. Play() on a
			     track that is already playing is not guaranteed to do anything —
			     and doing nothing is exactly what must not happen here, because the
			     Play is the replicated announcement this exists to make. Stopping
			     first guarantees the next Play is a real state change with a real
			     event behind it.

			     Free of visual cost at its loop point, which is the only place this
			     runs. ]]
			idle:Stop(0)
			idle:Play(0, 1, if self.rate > 0 then self.rate else 1)
		end
	end

	local humanoid = self.humanoid
	if humanoid.Health <= 0 then
		return
	end

	--[[
		Airborne first. A zombie dropping off a catwalk is moving fast in a
		direction, and asking its speed would put it into a run cycle mid-air.

		── BUT CORROBORATED, BECAUSE THE STATE MACHINE LIES ────────────────────
		This branch trusted Humanoid:GetState() alone and RETURNED, so speed was
		never consulted. A Humanoid that wrongly believes it is in Freefall —
		which is a per-model fault, caused by a HipHeight that does not match the
		rig's leg length, a HumanoidRootPart the floor ray misses, or legs left
		non-collidable — therefore played the FALL clip, looped, forever. The body
		walks around the map with a falling animation on it, and from the outside
		that is "this one is not using my walk", which is exactly the report.

		Believing the state machine is also unnecessary: whether a body is leaving
		the ground is directly observable. A falling body has vertical velocity; a
		body standing on a floor does not, whatever it says about itself. So the
		state picks WHICH airborne clip and the velocity decides WHETHER to play
		one, and a Humanoid stuck in the wrong state costs a few frames of the
		wrong gait instead of an entire life.

		Deliberately not FloorMaterial: a Humanoid that has failed to find the
		floor reports Air for the same reason it reports Freefall, so it would
		agree with the lie rather than catch it.
	]]
	local ok, humanoidState = pcall(humanoid.GetState, humanoid)
	if ok then
		local role = STATE_ROLE[humanoidState]
		if role and self.tracks[role] then
			local root = self.root
			--[[ No root to ask is the old behaviour: trust the state. Better than
			     refusing to play a fall clip at all on a body we cannot measure. ]]
			local rising = if root then math.abs(root.AssemblyLinearVelocity.Y) > AIRBORNE_SPEED else true
			if rising then
				self.airborneUntil = os.clock() + AIRBORNE_LASTS
			end
			if os.clock() < self.airborneUntil then
				self:setState(role, 0)
				return
			end
		end
	end

	-- A new order is believed for a moment, and after that the ground is. See above.
	local now = os.clock()
	local order = humanoid.MoveDirection.Magnitude * humanoid.WalkSpeed
	if math.abs(order - self.order) > 1 then
		local lasted = now - self.orderAt > ORDER_LASTED
		self.believeUntil = if order > MOVING_EPSILON and lasted then now + ORDER_BELIEVED else 0
		self.order = order
		self.orderAt = now
	end
	local speed = if carried then 0 elseif now < self.believeUntil then order else self.ground

	local current = self.current
	local striding = current == "walk" or current == "run"
	if speed > (if striding then STEP_UNTIL else STEP_FROM) then
		self.stoodFor = 0
	else
		self.stoodFor += dt
		if carried or not striding or self.stoodFor >= STAND_AFTER then
			self.otherFor = 0
			self:setState("idle", 0)
			return
		end
	end

	--[[ Which gait: by the order, or by the ground for a body nobody gives any (a charge,
	     a Versus player). A claw on the way and a stop are over before GAIT_HOLD is. ]]
	local pace = if order > MOVING_EPSILON then order else speed
	local gait = if pace >= runSpeed * RUN_FRACTION then "run" else "walk"
	if striding and gait ~= current then
		self.otherFor += dt
		if self.otherFor < GAIT_HOLD then
			gait = current
		end
	else
		self.otherFor = 0
	end
	self:setState(gait, speed)
end

--[[
	The death clip, and how long the body needs before it can be a ragdoll.

	Returns the clip's length in seconds, or 0 when there is no clip to play —
	which is the caller's signal to ragdoll immediately rather than wait. Nothing
	here knows about the ragdoll; it just answers "how long am I busy for", and
	GoreService decides what to do with that.

	`dying` is what keeps the clip alive through teardown. InfectedBrain destroys
	its animator moments after this, and destroy() stops every track it owns — so
	without the flag the death animation would be cancelled on the frame it
	started by the very cleanup that death triggers.
]]
function InfectedAnimator.playDeath(self): number
	local track = self.tracks.death
	if not track then
		return 0
	end

	self.dying = true
	--[[ The step goes out as the fall comes in. Cut off at once it left nothing under the
	     first frames of the clip, and the body stood straight for them before it fell.
	     The clip is Action4, so where both have a say the fall wins. ]]
	for name, other in self.tracks do
		if name ~= "death" and other.IsPlaying then
			other:Stop(DEATH_FADE)
		end
	end

	track.Priority = Enum.AnimationPriority.Action4
	track.Looped = false
	track:Play(DEATH_FADE)

	--[[ Length can be zero for a clip whose asset has not finished loading. Zero
	     would tell the caller to ragdoll on the same frame, which is the exact
	     behaviour this exists to replace, so it reports a floor instead. ]]
	return if track.Length > 0.05 then track.Length else DEATH_FALLBACK_LENGTH
end

--[[ Plays a non-looping track over the top of whatever is moving. Used for the
     attack swing, so the telegraph the config asks for is actually visible. The legs
     go on under it: see update. ]]
function InfectedAnimator.playOnce(self, role: string)
	local track = self.tracks[role]
	if track then
		track:Play(0.08)
	end
end

--[[ Cuts a one-shot off before its end. For a special that starts its real attack while
     its last claw is still playing: the arms are about to be raised by hand
     (InfectedBrain:telegraph), and the clip would turn the same shoulders. ]]
function InfectedAnimator.stopOnce(self, role: string)
	local track = self.tracks[role]
	if track and track.IsPlaying then
		track:Stop(0.1)
	end
end

--[[ True when a role has a real clip behind it. InfectedBrain asks about
     "attack" before posing the arms by hand: its C0 telegraph and a real swing
     both rotate the same shoulders, and doing both rotates them twice. ]]
function InfectedAnimator.has(self, role: string): boolean
	return self.tracks[role] ~= nil
end

--[[ Stands it where it is. For the moment the whole horde is held (a solo pause): nothing
     calls update until the game goes on, and the legs would run on the spot. ]]
function InfectedAnimator.stand(self)
	if not self.dying then
		self:setState("idle", 0)
	end
end

function InfectedAnimator.stopAll(self)
	-- Except the death clip, which is the one track that is SUPPOSED to outlive
	-- the thing that is stopping everything. See playDeath.
	if self.dying then
		return
	end
	for _, track in self.tracks do
		if track.IsPlaying then
			track:Stop(0.1)
		end
	end
	self.current = ""
	self.rate = -1
end

function InfectedAnimator.destroy(self)
	self:stopAll()
	--[[ A dying body's tracks are left alone. Destroying an AnimationTrack stops it, and
	     this runs while the body is still performing the collapse GoreService is
	     waiting on, with its last step fading out under it — the Animator itself
	     belongs to the Humanoid and goes with the corpse, so they have somewhere to
	     live without us. ]]
	if not self.dying then
		for _, track in self.tracks do
			pcall(function()
				track:Destroy()
			end)
		end
	end
	table.clear(self.tracks)
end

return InfectedAnimator
