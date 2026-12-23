--!strict
--[[
	AnimationConfig — animation ids the game supplies, per infected kind.

	There are three places an infected's movement can come from, and they are
	tried in this order:

	  1. Animations HARVESTED FROM THE RIG. PlaceholderFactory lifts any ids a
	     supplied model shipped with into an FL_Animations folder before it strips
	     the scripts. A rig that came with its own walk knows its own proportions
	     better than anything here does, so it wins.
	  2. THIS FILE. Ids supplied for the KIND, which is where an official Roblox
	     animation package goes.
	  3. Client/Effects/InfectedPoseController. Procedural, no assets, and the
	     fallback when the first two produce nothing.

	── WHY EACH ENTRY DECLARES ITS RIG ─────────────────────────────────────────
	A Roblox animation is a keyframe sequence addressed to NAMED JOINTS. An R6
	animation moves "Right Arm" and "Left Leg"; an R15 rig has no parts by those
	names, so the track loads, reports itself as playing, and animates precisely
	nothing.

	That failure is worse than doing nothing, because InfectedPoseController
	stands down for any rig with tracks playing — so an R6 clip on an R15 rig
	produces a body that is not animated by the clip AND not animated by the
	fallback, which is a T-pose that looks exactly like the bug it replaced.

	So the sets are keyed BY RIG rather than by kind, and a per-kind override is
	checked against the rig before it is used. There is a complete set for each
	build, so no body falls through to the procedural poser for want of a
	matching clip — that fallback is now for rigs that are neither.

	── OWNERSHIP ───────────────────────────────────────────────────────────────
	Roblox will only play an animation owned by the place's creator or by Roblox
	itself. The ids below are Roblox's own zombie package, so they load for
	anybody. An id from another user's account will silently fail to load, which
	is what the warning in InfectedAnimator is for.
]]

--[[ The one dependency this file has. RigUtil owns the R6/R15 test — see
     AnimationConfig.rigOf for why that must not be a second copy of the same
     expression. RigUtil requires GameConfig and Enums and nothing else, so there
     is no cycle. ]]
local RigUtil = require(script.Parent.Parent.Util.RigUtil)

local AnimationConfig = {}

export type AnimationSet = {
	--[[ "R6" or "R15": the joint names this set's keyframes address. Checked
	     against the actual rig, not against Humanoid.RigType, because a
	     hand-built model routinely reports one and is built as the other. ]]
	rig: string,
	--[[ Each role holds a LIST. More than one id means the body picks one at
	     spawn and keeps it, which is free variety: two Commons standing in the
	     same doorway idle differently. ]]
	idle: { number }?,
	walk: { number }?,
	run: { number }?,
	attack: { number }?,
	death: { number }?,
	jump: { number }?,
	fall: { number }?,
	climb: { number }?,
}

--[[
	Roblox's own zombie package, supplied as the default for every kind.

	Notes on what is and is not in it:

	  * Walk and run are the SAME id. That is how the package ships — the zombie
	    has one gait — and it is fine here because InfectedAnimator scales
	    playback rate to the body's real speed, so a Common at a full run plays
	    the same clip faster rather than skating.
	  * There is no attack in this package, so a Common's claw is drawn in code, by
	    every screen for itself (client Effects/InfectedMotion). Death IS here,
	    supplied separately — see the note on the R15 set for how it and the
	    ragdoll share one body.
	  * The package's "toolnone" is deliberately absent. It is the idle arm pose
	    for a character holding no tool, an overlay from Roblox's own Animate
	    script; nothing in this game holds a tool and nothing would ever play it.
]]
--[[
	The R6 set, and the one that matters most: PlaceholderFactory builds the
	Commons, the Hunter, the Jockey and the Tank as R6, so this is what nearly
	every body in a round is moving on. Only the Charger is R15.

	Idle, walk, jump and fall are this game's own now. The climb is still
	Roblox's, because nothing has replaced it and a clip that always loads beats
	an empty role — a zombie on a ladder with no climb falls back to the
	procedural poser mid-climb, which reads as a body pausing halfway up.

	── WALK AND RUN ARE THE SAME ID, DELIBERATELY ──────────────────────────────
	One gait, played faster. InfectedAnimator scales playback to the body's real
	speed, so a Common at a full run plays this clip fast and the same Common
	shambling at 9 plays it slow — which is the whole reason a second clip would
	be redundant rather than better — and why InfectedAnimator divides by the
	body's own SCALE as well as its speed, so a Tank with legs 2.35x as long
	takes 2.35x fewer strides to cross the same ground.

	── NO ATTACK ───────────────────────────────────────────────────────────────
	The R15 set below has an attack; this one does not. An R6 Common's claw is
	counted by the server (InfectedBrain:_poseArms) and drawn by every screen
	(client Effects/InfectedMotion). An attack clip here would take its place.

	This set has a death clip and the R15 one does not — see the note there. The
	one id that was in both is an R6 clip, so it was only ever doing anything
	here. The note on the R15 set also explains how a death clip and the ragdoll
	take turns on the same body, which is the part worth reading before adding
	one back.
]]
local ZOMBIE_R6: AnimationSet = {
	rig = "R6",
	--[[ One id where there used to be two. The pair was two of Roblox's package
	     idles, picked per body at spawn so a crowd did not breathe in unison;
	     that variety is worth having back the day there is a second idle to
	     have it with, and InfectedAnimator still picks at random from whatever
	     is listed. ]]
	idle = { 88066799384265 },
	walk = { 107080579371296 },
	run = { 107080579371296 },
	jump = { 100214172135324 },
	fall = { 133938170527213 },
	climb = { 125750800 },
	--[[ See the R15 note on death: the clip plays, and the ragdoll waits for it
	     rather than replacing it. Both only while GoreConfig.DeathAnimation is on. ]]
	death = { 85609984089861 },
}

--[[
	The R15 set. Richer than the R6 one: distinct walk and run clips, and a real
	attack swing — which InfectedBrain defers to for an ordinary claw, rather than
	have the same shoulders turned twice. A special's wind-up raises its arms even
	so: see InfectedBrain:telegraph.

	One idle rather than two. Both ids supplied were the same number, so listing
	it twice would have meant every body rolling between two identical clips and
	the variation being a lie.

	── THE DEATH CLIP AND THE RAGDOLL ──────────────────────────────────────────
	Kept here even though this set no longer declares a death clip, because it is
	the design note for whoever adds an R15 one — and because it explains why an
	R6 clip sitting in this set was so much worse than nothing.

	These two want the same body and only one of them can have it. Ragdolling
	DISABLES every Motor6D in the rig and puts the Humanoid into Physics state,
	so there is nothing left for a keyframe to drive — a death clip that plays
	after the ragdoll plays into a void.

	This used to be the reason there was no death clip at all. The answer is not
	to pick one: it is to order them. The clip plays first and the ragdoll WAITS
	for it, capped at GoreConfig.DeathAnimation.MaxHold so a long or broken clip
	can never leave a body standing. What the player sees is a body that dies and
	then falls, rather than one that is deleted upright and replaced with a sack.

	The wait is skipped entirely for a death that was never going to be tidy — a
	dismemberment, a gib, an incineration. A body coming apart at the shoulder
	does not first perform a clean collapse.
]]
local ZOMBIE_R15: AnimationSet = {
	rig = "R15",
	--[[
		NO DEATH CLIP, and its absence is load-bearing.

		85609984089861 was listed here as well as in the R6 set above. It is an R6
		clip — measured, not assumed: studio-scripts/CheckAnimations reads the
		KeyframeSequence's own Pose names, and they are Torso / Left Arm /
		Right Leg. An R15 rig has no joints by those names.

		What that cost, on every clean kill of all eight R15 specials: the track
		loaded and reported itself playing, so playDeath took its first branch,
		stopped the clips that WERE driving the rig with Stop(0), and returned
		0.97s. GoreService clamps that against a 1.1s cap it never reached,
		deferred the ragdoll by the full 0.97s — and, because the body is being
		held, applied NO knockback at all. So the special snapped from its run
		cycle into its rest pose, took no visible reaction to the shot, stood
		perfectly still for very nearly a second, and only then went limp.

		Strictly worse than having no death clip, which is what this now is:
		playDeath returns 0 for an absent track, GoreService ragdolls on the frame
		of the kill, and the knockback is applied. A body that is deleted upright
		and replaced with a sack is the thing the death clip was added to fix —
		but a clip that cannot move a single joint does not fix it, it just holds
		the corpse still while failing to.

		To give the specials a real collapse: upload an R15 death clip and declare
		it HERE, under R15 only. Everything downstream already works — the R6
		Commons exercise the whole path correctly. scripts/audit.py check 14
		fails the build if one id is ever declared under two rigs again.
	]]
	idle = { 3489171152 },
	walk = { 3489174223 },
	run = { 3489173414 },
	attack = { 3489169607 },
	jump = { 616161997 },
	fall = { 616157476 },
	climb = { 616156119 },
}

--[[
	SURVIVORS — one clip, and it is not a gait.

	Survivors run Roblox's own Animate script, which owns their walk, run, jump
	and idle and does a better job of it than anything here would. The one thing
	it will not do is pose the arm for something held, because that is the
	`toolnone` overlay it plays only for a real Tool — and this game's inventory
	is not built on Tools.

	The FALLBACK pose, for anything with no idle of its own in AnimationConfig
	.Weapon above — which today means melee, and anything added without a clip.

	These are Roblox's own ToolNone clips, one per rig build. Two properties make
	them the right answer rather than a hack:

	  * they key the RIGHT ARM and nothing else, so the legs keep walking, the
	    torso keeps leaning, and only the arm holding the gun is overridden;
	  * they are authored at Action priority, which is above Movement, so the
	    walk cycle does not fight them for the shoulder.

	Without one, a welded rifle swings from a running survivor's hand like a
	carried shopping bag. CarryVisualService plays it while the hands mount has
	something in it and stops it when the hands are empty.
]]
AnimationConfig.SurvivorHold = table.freeze({
	R6 = 182393478,
	R15 = 507768375,
})

--[[
	Weapon animations, by weapon CLASS rather than by weapon.

	Sixteen guns do not need sixteen reloads. What a reload looks like is decided
	by the magazine, not by the receiver — every box-fed gun in this roster is the
	same motion, the shotgun is the one that is not, and a pistol differs mainly
	in that one hand is doing it. Three sets cover the whole armoury and a new gun
	inherits the right one by declaring its class, which it already had to do.

	── WHERE THESE PLAY ────────────────────────────────────────────────────────
	On the CHARACTER, third-person, over the hold pose in SurvivorHold above —
	which is to say, on what your teammates see. They are not the first-person
	view: that is ViewmodelController, and it is procedural (springs and impulses,
	no assets), which is why a shot kicks the gun in your hands whether or not any
	of these ids resolve.

	That split is deliberate rather than an omission. A viewmodel wants to be
	frame-tight and weapon-specific and to never desync from the ammo counter; a
	third-person reload wants to read at twenty studs through smoke. Those are
	different problems and one clip cannot be good at both.

	── PRIORITY ────────────────────────────────────────────────────────────────
	The hold pose loops at Action. These layer above it: the draw at Action2, a
	shot at Action3, a reload at Action4 (CarryVisualService WEAPON_PRIORITY), so
	a shot fired the instant a reload finishes cannot half-override the reload
	that is still playing out. Roblox blends equal
	priorities by weight, which for two clips both keying the right arm looks like
	neither of them.

	── NO RIG GATE, ON PURPOSE ─────────────────────────────────────────────────
	The infected sets above are checked against the rig before they are used,
	because an R6 clip on an R15 body loads, reports itself playing, and stands
	the procedural poser down — producing a T-pose. Nothing is standing down here:
	a weapon clip that addresses the wrong joints simply does not move the arm,
	and the hold pose underneath it still holds. So these are played and left to
	AnimationCache to report if an id is unfetchable.
]]
export type WeaponAnimationSet = {
	fire: number?,
	reload: number?,
	--[[ `idle` REPLACES SurvivorHold for anything that declares one — it is the
	     same job done better, by a clip authored for this game's guns rather than
	     Roblox's generic ToolNone. `equip` plays once when the weapon changes.
	     Both are absent for melee, which keeps the generic pose. ]]
	equip: number?,
	idle: number?,
	--[[ Working the action AFTER a shot, for a gun that has an action to work.
	     Only the pump shotgun declares one. It is not part of `fire` because it
	     does not happen at the shot: the blast comes first and the hand moves a
	     beat later, and WeaponConfig.PumpPoint is where that beat is — the same
	     number the viewmodel and the pump sound already use, so what a teammate
	     sees and what the shooter feels land together. ]]
	pump: number?,
}

--[[
	Long guns. Shoulder-fired, two hands on the weapon, a magazine that goes in
	from below — which is the same motion whether it is an M4 or a Kriss, and the
	reason the marksman rifles take this set too.
]]
local FIRE_RIFLE = 92973496780914
local RELOAD_RIFLE = 72025071063219
local IDLE_RIFLE = 136810265016214

--[[
	Sidearms, revolver included. The reason these are not the rifle's is the OFF
	HAND: a pistol is held out in front on one arm with the other supporting, and
	reloaded by bringing that support hand across. A rifle clip played on a
	sidearm puts an arm where the gun is not.
]]
local FIRE_PISTOL = 111683203514533
local RELOAD_PISTOL = 113615308493373
local IDLE_PISTOL = 132900418012706

local FIRE_SMG = 126130498796830
local RELOAD_SMG = 105560973486853

--[[
	The shotgun, which is the only gun here with four rather than three.

	Its reload is shell by shell — InventoryService drives it one shell at a time
	and firing mid-reload keeps whatever went in — so the clip covers the cycle
	and the per-shell sound carries the count. And it is the only gun with an
	ACTION to work, which is what `pump` is: not part of the shot, a beat after
	it. See WeaponConfig.PumpPoint.
]]
local FIRE_SHOTGUN = 99806949982450
local RELOAD_SHOTGUN = 121969592245205
local IDLE_SHOTGUN = 75535245272034
local PUMP_SHOTGUN = 126191920793940

--[[
	The draw, which every gun really does share: a hand goes to the weapon and the
	weapon comes up, and at the distance a teammate sees it that reads the same
	whether what came up is an M4 or a Kriss.

	There used to be a hold beside it, 117670476393944, one two-handed low-ready
	for every gun. It lowers both arms, so the barrel points about 40 degrees
	down. Nothing plays it now: a sidearm, a shotgun and everything held like a
	rifle have holds of their own.

	Melee does not get the draw. It is one-handed and drawn differently, and it
	keeps Roblox's generic ToolNone from SurvivorHold above.
]]
local EQUIP_GUN = 125430658600847

AnimationConfig.Weapon = table.freeze({
	Rifle = table.freeze({
		fire = FIRE_RIFLE,
		reload = RELOAD_RIFLE,
		idle = IDLE_RIFLE,
		equip = EQUIP_GUN,
	}),

	--[[ The two marksman rifles take the rifle set. They are rifles — a scoped
	     Mk18 loads exactly like an unscoped one — and giving them their own row
	     would be two more places to edit for no visible difference. ]]
	Marksman = table.freeze({
		fire = FIRE_RIFLE,
		reload = RELOAD_RIFLE,
		idle = IDLE_RIFLE,
		equip = EQUIP_GUN,
	}),

	--[[ The belt-fed guns, the launchers and the loot-room specials take the
	     rifle set too. They had no row at all, so to every teammate an M249 or
	     an RPG fired with frozen arms and its whole five-second reload was a
	     survivor standing still. A box or a tube is still a long gun held
	     across the chest, and the rifle motion reads as exactly that. ]]
	LMG = table.freeze({
		fire = FIRE_RIFLE,
		reload = RELOAD_RIFLE,
		idle = IDLE_RIFLE,
		equip = EQUIP_GUN,
	}),
	Launcher = table.freeze({
		fire = FIRE_RIFLE,
		reload = RELOAD_RIFLE,
		idle = IDLE_RIFLE,
		equip = EQUIP_GUN,
	}),
	Special = table.freeze({
		fire = FIRE_RIFLE,
		reload = RELOAD_RIFLE,
		idle = IDLE_RIFLE,
		equip = EQUIP_GUN,
	}),

	--[[ Held level, on the rifle's hold. They were the last guns on the low-ready
	     (see EQUIP_GUN), so a friend with a UMP shot at zombies with it pointing
	     at the floor.

	     The rifle's shot comes with the rifle's hold. A shot starts again from the
	     hold for every round, so one made over a lower pose would saw the gun up
	     and down ten to eighteen times a second. The reload is the SMG's own: it
	     happens once, and a gun that dips for its magazine is a gun being
	     reloaded. ]]
	SMG = table.freeze({
		fire = FIRE_RIFLE,
		reload = RELOAD_SMG,
		idle = IDLE_RIFLE,
		equip = EQUIP_GUN,
	}),

	--[[ The one genuinely different reload in the game — shell by shell, and
	     InventoryService drives it a shell at a time. The clip here covers the
	     whole sequence; the per-shell sound is what actually carries the count. ]]
	Shotgun = table.freeze({
		fire = FIRE_SHOTGUN,
		reload = RELOAD_SHOTGUN,
		idle = IDLE_SHOTGUN,
		pump = PUMP_SHOTGUN,
		equip = EQUIP_GUN,
	}),

	--[[ Covers the revolver as well. A .357 is loaded very differently from an
	     M1911 in life and identically here, because both are "the off hand comes
	     across" at the distance anybody sees it from. ]]
	Pistol = table.freeze({
		fire = FIRE_PISTOL,
		reload = RELOAD_PISTOL,
		idle = IDLE_PISTOL,
		equip = EQUIP_GUN,
	}),

	--[[ Melee has no fire or reload and wants none: the swing is MeleeService's
	     arc and the viewmodel's kick, and a clip keying the right arm would fight
	     both. It has no idle or equip either — see EQUIP_GUN above. ]]
})

--[[
	What to play when a class's own clip cannot be fetched.

	Roblox refuses to play an animation that is not owned by the place's creator
	or by Roblox itself, and it refuses it SILENTLY — LoadAnimation returns a
	perfectly ordinary track that never moves anything. Four ids in this file
	were in that state at one point, which was four guns out of five with no
	visible shot and no visible reload in third person, and nothing in the log
	except one warning per id.

	All of them have since been re-uploaded, so as of now this engages for
	nothing. It stays because the failure it covers is silent and the ids above
	are supplied rather than derived: a re-upload under the wrong account, an
	asset moderated, a new gun given a borrowed id — any of those puts a class
	right back into that state, and borrowing the SMG's pair is a far better
	answer than a gun that does not move.

	The SMG's are the spares because they are the ids that have never once been
	refused; a fallback that might itself be refused is not a fallback.

	Deliberately no `pump` spare. A missing pump is a flourish that does not
	play. A missing shot is a gun that looks broken, and those are not the same
	thing to trade for.

	CarryVisualService consults AnimationCache.hasFailed, so this only ever
	engages for an id Roblox has actually refused.
]]
AnimationConfig.WeaponFallback = table.freeze({
	fire = FIRE_SMG,
	reload = RELOAD_SMG,
})

--[[ The set for a weapon class, or nil for one with no animations — which is
     melee, and is not an error. ]]
function AnimationConfig.forWeaponClass(class: string?): WeaponAnimationSet?
	if typeof(class) ~= "string" then
		return nil
	end
	return AnimationConfig.Weapon[class]
end

--[[
	Keyed by the rig, because that is what actually decides whether a clip can
	play at all. A kind only needs naming when it should move differently from
	every other zombie of the same build — and none of them do.
]]
AnimationConfig.ByRig = table.freeze({
	R6 = ZOMBIE_R6,
	R15 = ZOMBIE_R15,
})

--[[
	Per-kind overrides, keyed by Enums.Infected, consulted before ByRig.

	Empty on purpose: every kind is a zombie, and the rig it was built as is the
	only thing that changes which clips address its joints. A row here is for the
	day the Witch should idle differently from a Common, not for rig differences.
]]
AnimationConfig.Infected = table.freeze({} :: { [string]: AnimationSet })

--[[
	Every animation id this game declares, once each.

	For preloading. An AnimationTrack whose asset has not arrived yet plays
	NOTHING — it reports itself as playing, its Length is zero, and nothing moves
	— so the first zombies of a fresh server animate only if the clips happen to
	already be in the content cache. That is exactly the shape of "sometimes my
	animations do not load".

	Enumerated here rather than in the animator because this file is the only
	place that knows what has been declared, and a set added below would
	otherwise have to be remembered in two places.
]]
function AnimationConfig.allIds(): { number }
	local seen: { [number]: boolean } = {}
	local out: { number } = {}

	local function take(value: any)
		if typeof(value) == "number" and not seen[value] then
			seen[value] = true
			table.insert(out, value)
		end
	end

	local function takeSet(set: any)
		if typeof(set) ~= "table" then
			return
		end
		for role, ids in set do
			if role ~= "rig" and typeof(ids) == "table" then
				for _, id in ids do
					take(id)
				end
			end
		end
	end

	for _, set in AnimationConfig.ByRig do
		takeSet(set)
	end
	for _, set in AnimationConfig.Infected do
		takeSet(set)
	end
	for _, id in AnimationConfig.SurvivorHold do
		take(id)
	end
	--[[ And the weapon clips, which matter here more than most: a reload is a
	     two-second animation the player is standing still for, and one that has
	     not arrived yet is two seconds of a survivor doing nothing visible while
	     their ammo count refills. ]]
	for _, set in AnimationConfig.Weapon do
		take(set.fire)
		take(set.reload)
		take(set.equip)
		take(set.idle)
		take(set.pump)
	end
	--[[ And the spares. No gun fires the first of them as its own, so this is the
	     only line that fetches it, and an unpreloaded fallback would be a
	     fallback that also plays nothing. ]]
	for _, id in AnimationConfig.WeaponFallback do
		take(id)
	end

	return out
end

--[[ "R6" or "R15", from the joints the model actually has rather than from
     Humanoid.RigType. A supplied rig frequently reports R6 while being built
     with R15 limb names, and it is the NAMES an animation addresses. ]]
function AnimationConfig.rigOf(model: Model): (string, string?)
	--[[ RigUtil owns the test. The skeleton a repair BUILDS on an unrigged body
	     and the clip set played on it afterwards have to be the same answer, and
	     two copies of the same expression is a pair that can drift into loading
	     an R6 clip onto R15 joints — which plays, reports itself as playing, and
	     moves nothing. ]]
	--[[ Both returns forwarded: the second is the part name that decided an R15
	     verdict, which the boot summary prints so a wrong answer names its own
	     cause instead of being a bare label to argue with. ]]
	return RigUtil.rigTypeOf(model)
end

--[[
	The set to use for a body: its kind's override if it has one, otherwise the
	set for the rig it was built as.

	Returns nil when nothing matches, which is not an error — it is the signal
	that this body belongs to the client's procedural poser.
]]
function AnimationConfig.forInfected(kind: string, rig: string): AnimationSet?
	local override = AnimationConfig.Infected[kind]
	if override then
		--[[ An override still has to address the right joints. A row written for
		     an R6 Witch, applied to a Witch someone later rebuilt as R15, would
		     load and animate nothing — so it is checked, not trusted. ]]
		return if override.rig == rig then override else nil
	end
	return AnimationConfig.ByRig[rig]
end

--[[
	How fast a walk or run clip has to play to match the body's actual speed.

	The server plays it at this (InfectedAnimator), and every screen holds its own copy
	of the body to it (InfectedPoseController's matchLegs).

	A zombie moving at 21 studs/sec playing a 16 studs/sec walk cycle is the
	"moonwalking" look; matching the rate fixes it for free.

	── AND BY THE BODY'S SIZE, WHICH IS THE HALF THAT WAS MISSING ──────────────
	Stride length goes with LEG length. A rig scaled 2.35x covers 2.35x the
	ground per cycle of the same clip, so the speed it should be measured against
	is 16 * 2.35, not 16.

	Dividing by the bare 16 was not a small error. The Tank walks at 16 studs —
	faster than a Common shambling at 9 — so it played its walk at 1.0x while the
	Common played at 0.56x: the heaviest thing in the game had the briskest gait
	in it, and its feet slipped 2.35x on every step. Now it plays at 0.43x, which
	is both slower than any Common and the rate its own legs actually imply.

	Every kind gets this, not just the Tank: the Jockey at 0.82x scale takes
	quicker steps for the same ground, the Charger at 1.25x takes longer ones.
]]
local BASE_WALK_SPEED = 16
--[[
	The floor is a fraction of a body's NATURAL gait, so it scales with the body.
	A flat 0.5 sat above the Tank's correct 0.43 and would have clamped away the
	entire fix above.

	0.25 rather than the 0.5 it was, because the job it was written for is now
	done elsewhere. It was there to stop a STATIONARY body playing at half rate —
	but a stationary body is in the `idle` role now, which is not rate-matched at
	all, so the floor sees one only for the moment before its legs stop. What it
	still guards is the band between that and a real walk, where the raw ratio
	approaches zero and AdjustSpeed(0) would freeze the clip into a statue
	mid-step.

	At 0.5 it was also clamping a body that genuinely walks slowly: the Witch
	shambles at 5 studs, wants 0.30x, got 0.50x, and slipped 60% on every step.
	The floor now sits below her, and above only speeds too small to read.

	The ceiling does not scale. It is about the clip becoming an unreadable blur,
	and 2.4x looks the same on any size of body.
]]
local MIN_RATE = 0.25
local MAX_RATE = 2.4

function AnimationConfig.gaitRate(speed: number, scale: number): number
	return math.clamp(speed / (BASE_WALK_SPEED * scale), MIN_RATE / scale, MAX_RATE)
end

return table.freeze(AnimationConfig)
