--!strict
--[[
	GameConfig — global rules that are not weapon-specific or enemy-specific.

	Survivor health, revive timings, friendly fire, and the hit-region multipliers
	that make headshots the point of the game.
]]

local Enums = require(script.Parent.Parent.Enums)
local BetaConfig = require(script.Parent.BetaConfig)

local GameConfig = {}

--[[
	Which build of the code this place is actually running.

	Printed in the server's boot banner, and it exists because a pasted log could
	not answer the one question that had to be answered first: is this the code
	with the fix in it, or the code from before it? Every line number in a Roblox
	log belongs to a file that may not have changed, so matching them proves
	nothing, and the absence of a new warning means either "fixed" or "not synced"
	with no way to tell which.

	BUMPED BY HAND on every push. That is deliberate rather than lazy: there is no
	build step here — Rojo syncs source files straight into the place — so there
	is nothing to inject a commit hash from, and a stamp that lies is worse than
	none. If it is stale, the log says so honestly: the code in Studio is at least
	as new as this date, and no newer than the push that set it.
]]
GameConfig.BuildStamp = "2026-12-29-alpha80d2"

--[[
	What the game calls itself, on screen.

	Separate from BuildStamp above, and the two answer different questions.
	BuildStamp is for the developer — a date in the server log that says how new
	the code in Studio is. This is for the PLAYER: it goes in the corner of the
	main menu and its whole job is to set an expectation before anybody presses
	PLAY. Somebody who knows they are in an alpha reports a bug; somebody who
	thinks they are in a finished game leaves.

	── AND THE TESTING NUMBER IS GONE ──────────────────────────────────────────
	Four builds carried "ALPHA TESTING 1" through "4", and that trailing number
	was doing a real job: a tester who played the last one and saw the same
	string had no way to tell whether the thing they reported was ever looked at.
	It was a number for a closed room.

	This build leaves the room. "0.9 ALPHA" says the two things a player walking
	in now actually needs — this is not finished, and it is not a private test
	they were let into. Somebody who knows they are in an alpha reports a bug;
	somebody who thinks they are in a finished game leaves; and somebody who
	thinks they are in a test that ended in September wonders why the servers are
	up.

	BuildStamp above keeps the build identity, which is where it belonged all
	along: it is the developer's answer to "how new is the code in this server",
	and it never needed to be on a menu.

	On the day Beta goes out it says so by itself (Config/BetaConfig).
]]
GameConfig.Version = if BetaConfig.Out then BetaConfig.Version else "0.9 ALPHA"

--[[
	Whose game this is.

	Every account named here owns everything: every weapon, every ability, every
	pass, and every code-restricted thing, without buying, redeeming or unlocking
	any of it. It is a development grant — the person building the game should not
	have to earn their way to the content they are testing.

	── ONE LIST, AND EVERY OWNERSHIP QUESTION READS IT ─────────────────────────
	The alternative is a flag sprinkled through four services, and the way that
	fails is silent and specific: one of them gets missed, the owner tests
	everything but the fifth thing, and finds out the fifth thing is broken from
	somebody else. ProfileService.unlockedSet, ProfileService:ownsAbility,
	PassService:owns and CodeConfig.allows all ask this and nothing else.

	── BY USERID, AND ONLY EVER ON THE SERVER ──────────────────────────────────
	A UserId because a username can be changed and this grant should survive one.
	And the check is only ever made against `player.UserId` on the SERVER, which
	Roblox fills in from the connection — a client cannot claim to be one of these
	any more than it can claim to be somebody else.

	This file is shared, so a client can READ the list. That is fine and is not a
	secret: knowing an owner's id grants nothing, and the client needs it to draw
	its own screens correctly rather than showing the owner locks that do not
	apply to them.
]]
GameConfig.Owners = table.freeze({
	1729528634, -- spacecase201
})

--[[ Whether this player owns the game. Takes a Player rather than an id so no
     call site can accidentally pass something a client chose. ]]
function GameConfig.isOwner(player: any): boolean
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false
	end
	local id = player.UserId
	for _, owner in GameConfig.Owners do
		if owner == id then
			return true
		end
	end
	return false
end

GameConfig.MaxSurvivors = 4
GameConfig.RespawnClosetsEnabled = true

--[[
	What a bullet is worth by where it lands. The head is two and a half times the
	chest, so a rifle puts a plain Common down with two there where the chest takes four.
	An arm is half and a leg a little more than half, so shooting low costs a careless
	player a magazine on the same crowd.
]]
GameConfig.HitRegionMultipliers = table.freeze({
	[Enums.HitRegion.Head] = 2.5,
	[Enums.HitRegion.Torso] = 1.0,
	[Enums.HitRegion.Arm] = 0.5,
	[Enums.HitRegion.Leg] = 0.6,
})

--[[
	The same for a swing. A blade or a bat that lands puts a plain Common down wherever it
	lands, which is what a player buys it for, so it does not lose half on an arm.
]]
GameConfig.BladeRegionMultipliers = table.freeze({
	[Enums.HitRegion.Head] = 4.0,
	[Enums.HitRegion.Torso] = 1.0,
	[Enums.HitRegion.Arm] = 0.72,
	[Enums.HitRegion.Leg] = 0.78,
})

--[[
	And on a boss the team stands and fights (InfectedConfig.PeakBosses), for both. There is no
	missing a head that size, so at two and a half times the chest it was not a weak spot but
	where everybody shot, and with a blade, at four times, a Tank for one player fell to one swing.
	A swing is worth half of what it is on anything else, which is still as much as a rifle does.
]]
GameConfig.BossRegionMultipliers = table.freeze({
	[Enums.HitRegion.Head] = 1.25,
	[Enums.HitRegion.Torso] = 1.0,
	[Enums.HitRegion.Arm] = 0.8,
	[Enums.HitRegion.Leg] = 0.8,
})
GameConfig.BossBladeScale = 0.5

--[[ A special that has hold of somebody takes this many times as much, from everything. They have a lot
     of health (GameModeConfig.SpecialHealth), and a friend on the floor cannot wait for all of it. ]]
GameConfig.HolderTakes = 2

--[[ And while it has them, and for HeldGrace seconds after, a plain zombie does only this much of its damage to them.
     The crowd used to pile onto whoever was held, and that and not the special killed them: every grab was a death,
     most of all in the seconds after a friend had freed them. This way a grab is a call for help, with the time to
     answer it and to get away. ]]
GameConfig.HeldTakesFromCommons = 0.3
GameConfig.HeldGrace = 3

--[[
	Maps Roblox rig part names onto hit regions. Covers R6 and R15 so the combat
	code never has to care which rig type a model uses. Anything not listed here
	falls back to Torso, which is the safe, unsurprising default.
]]
GameConfig.PartRegions = table.freeze({
	Head = Enums.HitRegion.Head,
	-- The supplied Hunter rig carries a visible "FakeHead" over a hidden "Head".
	-- Without this line a shot that visibly lands on the head resolves as a torso
	-- hit: none of the head's damage, no headshot counted, no decapitation. A hitbox
	-- that disagrees with what the player can see is the worst bug a shooter has.
	FakeHead = Enums.HitRegion.Head,
	--[[ The Tongue's tongue. It is the creature's whole silhouette at range —
	     the part a player actually aims at while it is dragging a teammate — and
	     scoring it as a torso hit meant the shot that looks like the obvious
	     answer was worth the least. Head, so shooting the tongue is worth what
	     shooting the Tongue is worth. ]]
	tongue = Enums.HitRegion.Head,
	UpperTorso = Enums.HitRegion.Torso,
	LowerTorso = Enums.HitRegion.Torso,
	Torso = Enums.HitRegion.Torso,
	HumanoidRootPart = Enums.HitRegion.Torso,

	LeftUpperArm = Enums.HitRegion.Arm,
	LeftLowerArm = Enums.HitRegion.Arm,
	LeftHand = Enums.HitRegion.Arm,
	RightUpperArm = Enums.HitRegion.Arm,
	RightLowerArm = Enums.HitRegion.Arm,
	RightHand = Enums.HitRegion.Arm,
	["Left Arm"] = Enums.HitRegion.Arm,
	["Right Arm"] = Enums.HitRegion.Arm,

	LeftUpperLeg = Enums.HitRegion.Leg,
	LeftLowerLeg = Enums.HitRegion.Leg,
	LeftFoot = Enums.HitRegion.Leg,
	RightUpperLeg = Enums.HitRegion.Leg,
	RightLowerLeg = Enums.HitRegion.Leg,
	RightFoot = Enums.HitRegion.Leg,
	["Left Leg"] = Enums.HitRegion.Leg,
	["Right Leg"] = Enums.HitRegion.Leg,

	-- The Hunter's back hump. Real body mass rather than decoration, so it takes
	-- hits like a torso instead of passing them through.
	Hunch = Enums.HitRegion.Torso,
})

--[[
	Geometry that sits ON a rig rather than being part of it.

	These are made non-queryable when a rig is imported, so a shot passes straight
	through them to the body underneath. That is the only correct answer for
	anything overlaying the HEAD: hair and hoods are routinely modelled larger
	than the skull they cover, so scoring them as a head hit hands out free
	headshots, and scoring them as a torso hit — which is what an unrecognised
	part defaults to — silently eats the headshot the player actually earned. A
	part that cannot be queried at all avoids both: the ray keeps going and
	resolves on the real head.

	`Handle` is here because Roblox names every Accessory's part that, and
	hand-built rigs routinely weld a loose one on for a claw or a prop. Nothing
	the player shoots should ever resolve on a prop.
]]
GameConfig.PassThroughParts = table.freeze({
	Hair = true,
	Hood = true,
	Hat = true,
	Cap = true,
	Mask = true,
	Handle = true,
})

--[[ Survivor health model, lifted from L4D2 because it is very well balanced. ]]
GameConfig.Survivor = table.freeze({
	MaxHealth = 100,
	StartHealth = 100,

	-- Below this you limp, breathe hard, and every infected can hear you.
	HurtThreshold = 40,
	--[[
		── FASTER, AND LESS OF A SAWTOOTH ──────────────────────────────────────
		These were 11 / 16 / 22 and the game felt heavy. Raising them is half the
		fix; the other half is the stamina economy below, because of how sprint is
		actually granted: _computeWalkSpeed hands you SprintSpeed whenever you have
		any stamina at all, so at the old drain/regen a survivor oscillated 22 for
		0.96s, 16 for 1.39s, forever — an average of about 18.5 that never held
		still long enough to feel like a speed.

		Simulated over two minutes rather than reasoned about, because the first
		attempt at these numbers was wrong: raising the speeds and the regen made
		the game faster and left the oscillation exactly where it was, since a
		survivor only recovers to SPRINT_RECOVER_FRACTION before spending it again.
		Fixing it took all three — speed, drain, and that fraction.

		    before   18.6 studs/s average, 49 speed changes a minute
		    after    23.9 studs/s average, 12 speed changes a minute

		29% faster, and the cycle goes from one change every 1.3 seconds to one
		every five — roughly seven seconds of sprint bought back over three. That
		second number is most of what "faster" actually means to a player: the old
		build never held a speed long enough for it to feel like one.
	]]
	LimpWalkSpeed = 12,
	NormalWalkSpeed = 18,
	SprintSpeed = 26,

	--[[ Crouching. A real slowdown rather than a token one — the trade is that
	     you are a smaller silhouette and your shots settle, and neither is worth
	     anything if you can still cross a street at walking pace. Roblox has no
	     native crouch, so this is the whole of it: speed, and a camera that drops
	     to where the head now is. ]]
	CrouchSpeed = 9,
	CrouchCameraDrop = 1.6, -- studs the view lowers by

	--[[
		What crouching does to the cone of fire, as a multiplier on the whole of
		it — base, movement penalty and recoil bloom alike.

		The comment above this block has claimed since it was written that the
		trade for the speed is "a smaller silhouette and your shots settle". The
		silhouette was real. The settling was not implemented at all, so crouching
		was a pure loss: two thirds of your speed for nothing.

		A multiplier rather than a flat subtraction so it scales with the weapon.
		A tenth of a degree off a shotgun is nothing and off a sniper is most of
		its cone; a third off either is the same decision. It multiplies bloom too,
		which is what makes crouching worth doing with an automatic specifically —
		the same thing crouch-spraying does in Counter-Strike.

		Applied identically by BallisticsService and by WeaponController, because
		the crosshair renders this number and the server fires it. If the two ever
		disagree the crosshair is lying about where the bullet goes, which is worse
		than having no crosshair.
	]]
	CrouchSpreadMultiplier = 0.65,
	--[[ Drain down and regen up together — see the note on the speeds, and note
	     that SPRINT_RECOVER_FRACTION in SurvivorService is the third term. The bar
	     is still a real resource; it just stops being the thing that governs your
	     speed several times a second. ]]
	SprintStaminaDrain = 12, -- per second
	SprintStaminaRegen = 30, -- per second
	MaxStamina = 100,

	-- Temp (white) health decays. Pills give a lot that drains; adrenaline gives
	-- less but drains faster and makes everything else quicker.
	PillHealth = 50,
	PillDecayPerSecond = 0.55,
	AdrenalineHealth = 25,
	AdrenalineDecayPerSecond = 1.4,
	AdrenalineDuration = 15,
	AdrenalineSpeedBonus = 1.25,
	AdrenalineUseSpeedBonus = 1.5, -- heals and revives are faster under adrenaline

	MedkitHealPercent = 0.8, -- heals 80% of health missing, like L4D2
	MedkitUseTime = 5.0,
	MedkitAllyUseTime = 5.0,

	-- Incapacitation
	IncapHealth = 300,
	IncapBleedPerSecond = 2.0,
	IncapWeapon = Enums.Weapon.M1911A1,

	--[[
		Whether a survivor can hurt another survivor at all.

		Off. Left 4 Dead's friendly fire is a real tension and the damage pipeline
		still knows how to apply it — DirectorConfig carries a per-difficulty
		multiplier and the melee case is separately zeroed — but a public Roblox
		server is not four friends on voice chat, and a teammate who can end your
		round by holding a trigger is a griefing tool before it is a mechanic.

		Blocked rather than merely reduced: at any non-zero multiplier the answer
		to "can you kill me" is yes given enough bullets, and the whole point is
		that it is no. The shooter is told, once, rather than being left to wonder
		why nothing happened.
	]]
	FriendlyFireEnabled = false,

	--[[ Seconds between friendly-fire warnings for one shooter. Long enough that
	     emptying a magazine into a teammate produces one message rather than
	     thirty, short enough that a second incident later still says something. ]]
	FriendlyFireWarnCooldown = 4,
	ReviveTime = 5.0,
	--[[ What you stand up with, and how much of it is yours to keep. The rest is on loan and
	     drains. More than somebody who died comes back with (GameModeConfig's RespawnHealth),
	     so that getting a friend up is always better for them than leaving them there. ]]
	ReviveHealth = 40,
	ReviveOwnHealth = 10,
	--[[ And what whoever got them up is lent for it, for a while. Off the floor only: a pull
	     up from a ledge takes a second and costs nobody anything. ]]
	RescuerHealth = 15,

	--[[
		A REVIVE YOU CAN FIGHT FOR. A Common's claw, on either of the two, makes the bar stand
		still for ReviveHeldUp seconds and takes nothing off it. A special, a boss, or going
		down yourself empties it. Letting go to shoot something keeps what there was for
		ReviveKept seconds, for whoever takes hold next.

		It was five whole seconds without a scratch, with the clock back at nothing after every
		one, and in a horde nobody ever got that: 38 of 43 holds came to nothing.
	]]
	ReviveHeldUp = 0.5,
	ReviveKept = 4,
	--[[ What a Common's claw is worth on somebody on the floor. A crowd round a friend had them
	     dead in under five seconds, and getting them up takes five. ]]
	IncapClawScale = 0.35,
	--[[ With less than this share of their time left, somebody down or hanging cries out, once
	     each time they go down (SurvivorService.fading). ]]
	IncapCryAt = 0.2,

	--[[
		ALONE AND HELD. With nobody else on their feet, somebody an infected has hold of can
		tear themselves free: this many taps on SHOVE inside so many seconds. It costs health,
		never the last of it, and cannot be done again for a while. Never while a friend is up,
		or a pin would be nobody's business but your own.
	]]
	TearFreeTaps = 6,
	TearFreeWithin = 4,
	TearFreeCost = 25,
	TearFreeAgain = 90,
	TearFreeStagger = 1.5,

	--[[ A friend is offered your medkit below this much health of their own, or with a fall
	     against them that it would wipe. Not for a scratch. ]]
	HealAllyBelow = 70,

	--[[ Whoever is put back into the round stands at least this many studs from everybody else, if there is room
	     beside them (Survivors/SpawnApart). 0 puts them down where they were told to be, whoever is there. ]]
	SpawnApart = 3.5,

	MaxIncapsBeforeDeath = 2, -- the third down kills you

	--[[
		How many times a survivor may DIE in one round before they are out of it.

		The incap ledger above is the small version of this and runs on the same
		idea: a third down kills you, and a third death ends your round. Together
		they give a player who is having a bad time nine falls before the game
		stops handing them another one — enough that nobody is eliminated by one
		mistake, few enough that a player who keeps running into the horde stops
		costing their team a defibrillator every ninety seconds.

		A round is fifteen minutes. Three is a real budget across that and still
		short enough to be worth protecting, which is the whole point: it turns
		"I can always come back" into "we cannot keep doing this".

		Eliminated is NOT the same as leaving. They keep their body, they keep
		their score, they spectate the team, and the next round starts them at
		full health with a fresh ledger — see SurvivorService.spawnSurvivor.
	]]
	DeathsPerRound = 3,
	BlackAndWhiteHealth = 50, -- forced health cap while black & white

	LedgeHangTime = 60,
	LedgeHangDamagePerSecond = 1.0,
	LedgePullTime = 1.0,

	-- Friendly fire. Non-zero on purpose: it is what makes a horde scary in a
	-- doorway. Scaled well below 1 so it punishes carelessness without griefing.
	FriendlyFireMultiplier = 0.25,
	FriendlyFireMeleeMultiplier = 0.0,

	DefibReviveHealth = 50,
	DefibUseTime = 3.0,
	ClosetRescueTime = 1.5,
})

--[[
	THE FLASHLIGHT.

	AtmosphereService opens the round under a low orange sun and is pitch dark by
	the last waves. That ramp is the game's whole arc and it was, until this existed,
	pointed at nothing: the map goes black and the survivors have no way to see
	into it. This is the other half of the sentence the title is making.

	It is ALWAYS ON, and there is no toggle. Not an oversight — a decision:

	  * A toggle needs a key, and a keyboard has one to spare while a gamepad and
	    a phone do not. A light that only desktop players can turn back on is a
	    difficulty setting disguised as a control.
	  * There is no reason to want it off. It costs nothing, hides nothing, and
	    attracts nothing. The only outcome a toggle buys is a player who turned it
	    off by accident in a pitch-dark finale and does not know why they cannot
	    see. (If the Witch ever cares about being looked at, that changes, and
	    this is where the switch goes.)

	Two lights per survivor and they are not the same light. Everybody's gun
	carries one, so a teammate's beam sweeping a doorway is a real read at forty
	studs — that is the read L4D's flashlights actually buy. But a gun points
	where the ARM points and a player aims with the CAMERA, so the local player
	gets their own from the eye and suppresses their gun's. See
	Client/Effects/FlashlightController.

	Shadows are off on both, deliberately. Four shadow-casting spotlights in a
	horde is the single most expensive thing this game could ask a phone to draw,
	and the shadows themselves are invisible against fog this thick.
]]
GameConfig.Flashlight = table.freeze({
	Enabled = true,

	--[[ Wide, and not very bright. A tight bright cone reads as a searchlight and
	     blows out the first wall it touches; this is a hand torch in fog. The
	     range is deliberately shorter than the fog is deep, so the dark still
	     wins at distance and the light tells you about the room you are in. ]]
	Angle = 64,
	Brightness = 2.4,
	Range = 58,

	-- Tungsten, not white. A cold beam in an already-cold grade reads as a bug.
	Color = Color3.fromRGB(255, 241, 208),

	--[[ Right in front of something the player's own beam is turned down, as an eye would
	     close up. At full strength whatever is pale at arm's length is one white shape with a
	     glow round it: a paper on the wall, a white door, the money in a loot room. `Least` is
	     what is left of it `From` studs away and nearer, and from `Full` studs on it is all
	     there. `Ease` is how many seconds it takes to follow. Only walls and things do this,
	     never a body. ]]
	Near = table.freeze({ Least = 0.4, From = 5, Full = 24, Ease = 0.35 }),

	--[[ And it is turned down on what is pale, near or far. Bare white is as bright as it can get
	     long before it has all of this beam, so a white wall had no shape at 35 studs. `From` is how bright
	     a color has to be before anything happens, `To` is white, and `Takes` is the share of the
	     beam that goes there. A gray, yellow or dark hall gets all of it, as before. ]]
	Pale = table.freeze({ From = 0.62, To = 0.95, Takes = 0.45 }),

	--[[ Where the view light starts, from the eye: out in front of the hands, and a little up and
	     to the left. Off to a side on purpose: a beam projected exactly from the eye lights nothing
	     you can perceive as lit, because every surface it reaches is one you are looking at head-on
	     with no shading gradient at all.

	     AHEAD OF THE HANDS, because it was half a stud beside them. A white sleeve was one glowing
	     shape without an edge, and the brightest thing in the picture. From here both hands and the
	     gun are behind the light or beside its cone. `Clear` is how far it stays off whatever is
	     nearer than that. ]]
	ViewOffset = Vector3.new(-0.3, 0.45, -2.2),
	Clear = 0.7,
	--[[ What the hands and the gun get instead: a weak light of their own from over the left shoulder,
	     which ends before it reaches anything else. ]]
	Hands = table.freeze({ Offset = Vector3.new(-0.7, 0.9, 0.5), Brightness = 0.6, Range = 5 }),
})

--[[ The shove. L4D's most underrated verb: costs nothing, buys you a second. ]]
GameConfig.Shove = table.freeze({
	Range = 12,
	Arc = 70, -- degrees of cone in front of the player
	Cooldown = 0.55,
	StumbleDuration = 0.9,
	Force = 55,
	MaxTargets = 6,
	FatigueShoves = 4, -- consecutive shoves before the cooldown balloons
	FatigueWindow = 3.0,
	FatigueCooldown = 1.6,
	SelfDamageToPinned = 0, -- shoving a pinned teammate frees, never hurts them
})

--[[
	THE SLIDE: CROUCH pressed while running.

	Down on one leg with a burst of speed that bleeds away, the gun still up; then
	crouched if the key is still down, or up and running if it is not. A jump out of
	it takes the speed along.

	It is a dodge and a way to move with style, not a way to outrun anything. A
	minute of flat ground on Shared/Util/SlideMotion and the stamina above, every
	press on the first frame it could work and the wind spent the best way there is:

	    running            24.0 studs/s
	    slide jumps        23.8
	    slides, tapped     23.5
	    slides, held       22.8

	Under adrenaline, where running costs nothing: 32.5, 32.4, 31.7 and 29.1. So
	running stays the fastest way anywhere, which is what decides whether a horde is
	left behind.

	Client/Input/SlideController moves the body, since a player's own game owns their
	character's physics. The server (Survivors/SlideRules) says who may, takes the
	wind for it and tells everybody else.
]]
GameConfig.Slide = table.freeze({
	--[[ What counts as running: this many times the speed they would WALK at just
	     then, with whatever is in their hands and in their blood. Walking and
	     standing, the same key crouches as it always did. ]]
	RunMargin = 1.15,
	--[[ How long a run is remembered. On a keyboard the finger that lets go of
	     Shift is often the one on its way to Ctrl. ]]
	RunMemory = 0.2,
	--[[ A press this long before a slide could start is kept for it: the last
	     moment of the wait between two, or of a jump. ]]
	PressMemory = 0.2,
	--[[ And in the air with the key held down, as long as a jump takes. Jump, press
	     and land sliding: the server has slowed them to a crouch by then, so the run
	     they jumped with is what counts. ]]
	AirMemory = 0.5,

	--[[ Wind for one slide, of a hundred, on top of what running it costs. Spent on
	     running, the same fifteen are ten more studs than a walk; spent here, seven.
	     Three as fast as they come, and the running between, empty the bar. ]]
	StaminaCost = 15,
	-- From the end of one, or from touching down after a jump out of it.
	Cooldown = 0.7,

	--[[ Times the speed they were running at: 36 from a plain sprint of 26. The
	     same everywhere up to StartSpeedMax, which is what a light gun or
	     adrenaline would go past. ]]
	Boost = 1.4,
	StartSpeedMax = 37.5,
	-- Downhill gains a little on that, and no more than this.
	SpeedMax = 42,
	--[[ What the floor takes off, a second, and how much more of it every second:
	     36 to a crouch walk in 0.9 seconds and 22 studs, most of it lost at the
	     end, so the burst lasts long enough to be felt. ]]
	Friction = 18,
	FrictionRise = 27,
	--[[ And what a slope gives or takes: this times its rise over its run. A flight
	     of stairs down is worth more than the floor takes at first; the same stairs
	     up end a slide in half a second. ]]
	SlopePull = 60,
	--[[ Degrees a second the way they lean on the stick can bend it. Enough to go
	     round the car they are sliding at, not enough to turn a corner. ]]
	SteerRate = 90,
	-- Pulled back on instead, it stops them this much sooner.
	BrakeDrag = 45,
	--[[ Over once it is down to this much of the run it came out of. With the key up
	     that is walking pace, 18 of 26, and they are on their feet and running
	     again; held, it goes on to 10, which is a crouch. ]]
	RisesAt = 0.69,
	EndsAt = 0.385,
	MaxTime = 1.6, -- seconds, down the longest hill there is

	--[[ A jump out of it is as high as any other and keeps this much of the speed,
	     and the air takes AirDrag a second: 13 studs across where a running jump
	     clears 11. ]]
	JumpKeep = 0.92,
	AirDrag = 10,
	-- And over an edge, or in the air so long, the fall is theirs again.
	AirTime = 0.7,

	--[[ How long a slide's kill is still a slide's after it is over: the shot that
	     was already on its way. ]]
	KillGrace = 0.5,

	--[[ Commons in the way are knocked aside like a shove does it, without a
	     scratch, and never more than this many in one slide: a slide would otherwise
	     stop dead in a crowd, because a body does not pass through a body. Nothing
	     bigger moves for anybody. ]]
	TackleMax = 4,
	TackleWidth = 2.6, -- studs either side of the line they are sliding on
	TackleReach = 13, -- and no further ahead than this, however slow the connection

	-- What it looks like from inside, on top of a crouch (GameConfig.Survivor).
	CameraDrop = 2.4, -- studs the view lowers by, in place of CrouchCameraDrop
	CameraRoll = 3, -- degrees it leans
	CameraWiden = 7, -- degrees of field of view, at the start of it
})

--[[ Networked hit validation. The client raycasts for responsiveness and the
     server re-checks; these are the tolerances that keep that honest. ]]
GameConfig.HitValidation = table.freeze({
	--[[ A shot is resolved against the horde as the SHOOTER saw it. Their client
	     names the bodies its shot met on its own screen and where each stood;
	     the server takes its word for a body that really was within
	     SeenTolerance studs of there in the last MaxRewindTime seconds. Each
	     pellet is tried against those bodies first, where they stood, and one
	     that met a body there is cast by the server itself, walls and all, at
	     the same spot on it now. Everybody else is judged by where they are when
	     the packet lands, and with this off so is everybody. See
	     Combat/PositionHistory. ]]
	LagCompensation = true,
	MaxRewindTime = 0.5, -- 200 ms each way, and the engine's smoothing on top
	SeenTolerance = 3,
	MaxSeenBodies = 8, -- a shotgun blast into a crowd; more than this are not read
	PositionTolerance = 18, -- studs of slack on a claimed hit position
	MaxShotsPerSecond = 22, -- hard rate cap; above this the shot is dropped
	MaxRangeSlack = 1.15, -- claimed distance may exceed weapon range by this much
	RequireLineOfSight = true,
})

GameConfig.Interaction = table.freeze({
	Range = 14,
	PickupRange = 10,

	--[[
		Not through walls (Util/ReachClear).

		WallsClient: what lies near a player who is not looking at it is offered only when there is an open line
		to it. What the crosshair is on is offered as ever, because a line has met it already.

		WallsServer: the server asks the same before it hands a thing over or lets a hold on a friend or a crate
		begin. It says no WallRefusals times, and lets the next press on the same thing through, when each came
		within WallPatience seconds of the one before. The maps were built by hand, and a medkit that nobody can
		ever take is far worse than one that was taken through a wall: whoever does that stood within ten studs
		of it anyway.

		WallStare: and for the same reason, whoever looks straight at a thing for this many seconds is offered it
		after all.
	]]
	WallsClient = true,
	WallsServer = true,
	WallRefusals = 2,
	WallPatience = 4,
	WallStare = 2,

	--[[ A press that does nothing says why, in words and with a short sound. Off, those presses are silent, as they
	     were: a used crate, a defibrillator with nobody under it, a book with no weapon in hand, a thing the
	     server finds too far off, a hold that was broken off, an empty place in the hotbar. ]]
	SayWhy = true,
})

--[[
	Recoil, split into the part you SEE and the part that moves your shots.

	WeaponConfig's `recoilVertical` is one number and it used to do both jobs at
	once: the camera pitched up by it, and because the shot direction was read
	straight off the camera, your aim went with it. That is the harshest possible
	arrangement — every bit of punch you add to make a gun feel good is punch that
	throws the next round off target, so a satisfying gun and a controllable gun
	pull against each other.

	Two numbers instead. ViewScale decides how hard the camera kicks; AimFollow
	decides how much of that kick your bullets inherit. The gun keeps its punch
	and stops fighting you for it.

	CrosshairController draws the reticle at the direction the shot will actually
	take rather than at the middle of the screen, so the two never disagree — the
	reticle visibly drifts under the recoil and settles back, which is also the
	clearest read of "you are climbing" the game has.

	Shake and explosion impulses are excluded from the aim entirely, at any
	setting. A Tank landing next to you should rattle the frame; it should not
	steer your bullets, and it silently did.
]]
GameConfig.Recoil = table.freeze({
	--[[ The visible kick, as a fraction of WeaponConfig's recoilVertical /
	     recoilHorizontal. Below 1 the whole roster calms down together, which
	     beats editing fifteen pairs of numbers and losing the balance between
	     them. ]]
	--[[ Back to 1. It was cut to 0.7 and then 0.62 while the camera was
	     re-applying the whole kick every frame (CameraController's undo step
	     fixed that), so those cuts were answering a runaway, not the kick.
	     With the runaway gone, the ceiling and the settle curve below are
	     what keep a long spray in check. ]]
	ViewScale = 1.0,

	--[[ How much of that kick moves where the bullets go. At 1 this is the old
	     behaviour — the camera IS the aim. At 0 recoil is pure decoration and
	     the gun is a laser, which is worse: climb you have to fight is most of
	     what makes an automatic weapon a decision rather than a button. A third
	     leaves the mechanic intact and takes the shove out of it. ]]
	--[[ 0.6, up from 0.35 for the same reason as ViewScale: with the kick no
	     longer compounding, a third of it was about half a degree on a rifle
	     spray and the gun read as a laser. ]]
	AimFollow = 0.6,

	--[[
		THE SHAPE OF A BURST.

		Every shot used to kick the same amount. WeaponController counts a burst
		index and resets it after 0.35s of not firing, ShotPattern takes that
		index, CameraController's own header promises "the vertical climb is
		consistent enough to counter" — and none of it did anything: the index
		only stirred the random seed, so the first round of a burst and the
		twentieth kicked identically. Tapping was not more accurate than holding,
		which is the one thing recoil is for.

		Now the kick RAMPS. The first shot is FirstShotScale of the weapon's
		number and reaches full over ClimbShots, so every weapon's recoilVertical
		becomes a curve instead of a constant.

		Deliberately ramping UP TO the old value rather than past it: sustained
		fire kicks exactly as hard as it did before, and short bursts kick less.
		Nothing in the roster got harder to shoot.
	]]
	FirstShotScale = 0.5,
	ClimbShots = 5,

	--[[
		── AND THEN IT STOPS CLIMBING ───────────────────────────────────────────
		The ramp above used to be the whole shape: rise to full over seven shots
		and stay at full forever. That is a gun that climbs at a constant rate for
		as long as you hold the trigger, and with the spring's equilibrium sitting
		wherever impulse rate meets recovery, a long spray walks the camera at the
		sky. Reported as exactly that — "when people shoot guns and makes them go
		up high, i like that but its too much".

		The missing third of the curve is the PLATEAU and the decay after it. Real
		patterns rise hard, level off, and then convert what is left into a
		sideways sweep — which is what makes a long spray something you ride
		rather than something you fight, and what makes the first five rounds the
		part worth aiming.

		    shots 1-5      rise, 0.5x to 1.0x       the burst you aim
		    shots 6-12     fall to 0.25x            the spray that goes sideways

		── MEASURED, NOT GUESSED ───────────────────────────────────────────────
		Simulated against the real spring across the roster — AKM, M4, Vector,
		M60 — comparing peak climb before and after:

		    3-round tap        -7%
		    10-round burst    -20%
		    30-round spray    -21%

		Which is the shape the change was asked for: the kick a player says they
		LIKE is a tap, and it is almost untouched; the part that was too much is
		the long hold, and that is a fifth quieter. The dials are these three plus
		ViewScale, and a further pass at SettleShots 5 / SustainScale 0.22 /
		ViewScale 0.60 measures -10% and -29% if the spray still reads as too
		much in play.
	]]
	SettleShots = 6,
	SustainScale = 0.25,
	--[[ How many shots the fall from full to SustainScale takes. Gradual rather
	     than a step, because a gun that abruptly stopped kicking would read as
	     the recoil breaking rather than as the pattern flattening. ]]
	SettleFalloff = 6,

	--[[
		The ceiling, in degrees of accumulated climb.

		── AND IT IS A BACKSTOP, NOT THE MECHANISM ─────────────────────────────
		Worth being exact about, because the obvious story is wrong. The intuition
		is that a held trigger climbs without bound as impulses outrun recovery,
		and that a ceiling is what stops it. Simulated against the real spring —
		damping 0.78, speed = each weapon's recoilRecovery — that is not what
		happens: the spring reaches equilibrium within about ten shots and stays
		there. An AKM peaks at 2.2 degrees on shot ten and 2.3 on shot thirty.

		So sustained fire was never the runaway it feels like, and a ceiling
		generous enough to sound safe would have been decoration. Four degrees is
		chosen to sit just above the heaviest weapon in the roster at full spray
		(the M60 at 3.2 before this change, 2.3 after), so it binds on that gun
		and that gun only, and only when somebody empties a belt.

		What actually took the excess out is the SETTLE curve above: a 20-25%
		reduction in peak climb on a long burst and about 10% on a tap. This
		catches the case a future weapon with a slow recovery would otherwise
		find.

		Applied as headroom rather than as a clamp — see CameraController.
		addRecoil. A hard clamp stops the camera dead, which reads as hitting a
		wall; scaling by what is left reads as the gun running out of room.
	]]
	MaxClimbDegrees = 4,
	--[[ The fraction of that ceiling the impulse is untouched below. Without it a
	     cap scales every shot from zero and is a tuning knob rather than a limit
	     — see CameraController.addRecoil, which has the measurement. At 0.7 the
	     backstop starts at 2.8 degrees, which nothing in the roster reaches. ]]
	ClimbKnee = 0.7,

	--[[
		How much of the horizontal is a SHAPE rather than noise.

		It was NextNumber(-1, 1) — uniform, unbiased, unlearnable. That reads as
		the sight rattling rather than as the gun pulling, and it made
		recoilHorizontal a measure of how RANDOM a weapon is instead of how it
		behaves. Half of it is now a slow sweep keyed to the burst index, which is
		identical every burst and therefore counterable; the rest is still noise so
		it cannot simply be pre-aimed.

		DriftPeriod is in SHOTS, not seconds, so the sweep is a property of the
		pattern rather than of the fire rate — a 1100rpm Vector and a 550rpm M60
		trace the same shape, just at different speeds.
	]]
	HorizontalDrift = 0.55,
	DriftPeriod = 9,
})

GameConfig.Corpses = table.freeze({
	--[[
		How many corpses may exist at once. Past this one of them has to go, the
		oldest that nobody is looking at first (GoreConfig.Leaving).

		This is what actually decides whether a body lasts its corpseLifetime, and
		at 26 it decided "no": a horde puts 26 bodies on the floor in seconds, so
		every corpse was destroyed almost immediately no matter what its lifetime
		said. That is the "bodies disappear instantly" report, and the lifetime
		was never the thing to change.

		48 is affordable now for a reason rather than by hope. GoreService anchors
		a ragdoll once it has settled, so a corpse past its first second costs
		draw calls and no physics or physics replication — the cost this ceiling
		was defending against is only paid by the handful still falling.

		Deliberately NOT device-scaled, unlike the client-side gore budgets.
		Corpses are replicated instances that every client shares, so this is a
		server decision and one client's hardware cannot be allowed to decide how
		many bodies everyone else sees. The client-side budgets in GoreConfig are
		where a phone gets its relief.
	]]
	MaxRagdolls = 48,
	MaxGibs = 90,
	MaxBloodDecals = 160,
})

return table.freeze(GameConfig)
