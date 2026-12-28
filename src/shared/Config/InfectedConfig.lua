--!strict
--[[
	InfectedConfig — the enemy roster.

	Health values are deliberately close to Left 4 Dead 2's, because those numbers
	are load-bearing: a Common that dies to two rifle rounds in the head and three
	or four in the chest is what makes a horde readable, and a Tank that eats four thousand
	points is what makes a Tank an event rather than an obstacle.

	`headshotAlwaysKills` is off for everybody. While it was on for the Commons every
	gun in the shop killed every one of them with one bullet, and which gun it was
	and where the rest of the magazine went did not matter. The head pays through
	GameConfig.HitRegionMultipliers now, by what the gun does.
]]

local Enums = require(script.Parent.Parent.Enums)

export type AttackDefinition = {
	damage: number,
	range: number,
	cooldown: number,
	windup: number, -- telegraph time before damage lands; readable tells matter
}

export type InfectedDefinition = {
	id: string,
	displayName: string,
	health: number,
	isBoss: boolean,
	isSpecial: boolean,

	walkSpeed: number,
	runSpeed: number,
	chargeSpeed: number?, -- a Charger's charge, where that is not its run
	playedSpeed: number?, -- on foot in a player's hands (Versus), where that is not its run
	sprintChance: number, -- 0-1 odds this Common sprints rather than shambles
	turnSpeed: number, -- degrees per second the model may rotate
	jumpPower: number,

	headshotAlwaysKills: boolean,
	damageResistance: number, -- multiplier applied to all incoming damage
	stumbleResistance: number, -- 0 stumbles to any shove, 1 never stumbles
	burnDamagePerSecond: number,
	--[[ How long it burns after the last flame it stood in, in seconds. Nil: until it falls. ]]
	burnSeconds: number?,

	attack: AttackDefinition,

	-- Awareness
	sightRange: number,
	hearingRange: number,
	loseInterestTime: number, -- seconds with no target before returning to idle

	--[[ The folder under Assets/Infected this kind's models live in, when it is
	     not simply the id. The same escape hatch weapons have as `modelName`, and
	     for the same reason: an artist's folder is called what they called it,
	     and "Metallic Boss" holding a rig called "Metallic" is a perfectly
	     ordinary way to have organised it. Nil means the id is the folder. ]]
	modelFolder: string?,

	-- What the Director pays to spawn one, and how many may live at once
	spawnCost: number,
	maxAlive: number,

	-- Presentation
	bodyColor: Color3,
	accentColor: Color3,
	--[[ A blind multiplier on whatever the rig already is. Correct for the
	     grey boxes, which this project lays out itself and therefore knows the
	     size of — and a guess for anything an artist supplied, because the same
	     2.35 that makes a standard rig into a Tank makes an already-huge model
	     into something that does not fit down a street. See targetHeight. ]]
	scale: number,
	--[[ How tall this thing should END UP, in studs, whatever it arrived as.

	     Set it and the supplied-rig pipeline measures the model and works out the
	     multiplier itself, ignoring `scale`. That is the right question to be
	     asking for anything whose size is load-bearing: a boss has to read as
	     bigger than the last boss and still fit through the doors the last one
	     fits through, and neither of those is a fact about the artist's units.

	     Nil means "trust scale", which is every kind but the Metallic — the
	     Commons and the specials are all standard-sized rigs where a multiplier
	     means what it says. ]]
	targetHeight: number?,
	--[[ Half of the room its legs take on the floor, in studs, for the ones so big that
	     the solid part of them hangs over a survivor's head (Util/BigBody). It ends a
	     slide and keeps people from walking between its legs. Well inside its reach
	     (attack.range), and nil for whoever is stopped by bodies as they are. ]]
	legRadius: number?,
	--[[ For the same ones: how far from its victim it stops, from middle to middle along the
	     floor, in studs. Where its hands come down in its own pose, less half of a survivor.
	     Its reach (attack.range) goes from the middle of its body, which is higher up, and is
	     to be longer than this and a stud and a half. See InfectedBrain:_keepOff. ]]
	standDistance: number?,
	outlineColor: Color3, -- silhouette colour when highlighted through walls

	-- Gore tuning; see GoreConfig for how these combine with weapon gibPower
	gibThreshold: number, -- overkill damage past which the body comes apart
	--[[ Whether the body may BURST at all. Nil means yes, which is every kind
	     but the two that are meant to fall in one piece.

	     Separate from `dismemberable` because they are separate questions and
	     one flag answering both got the Boomer exactly backwards. A Boomer must
	     never lose an arm and must always pop; a Tank must do neither. Written
	     as one boolean, "cannot come apart" swallowed the pop as well, and the
	     one infected whose whole identity is bursting was the only special in
	     the game that could not. ]]
	gibbable: boolean?,
	dismemberable: boolean,
	corpseLifetime: number,
}

local InfectedConfig = {}

--[[
	What the infected themselves treat as dangerous ground.

	Worn by anything an infected should be able to REASON about rather than
	merely be hurt by — today the Spitter's acid, and nothing else. It exists
	because the Jockey steers, and steering had a special case for the Witch and
	no idea that a pool of acid was any different from carpet: it would drive a
	survivor past one and out the other side, which is the one place on the map
	the ride was already worth taking them.

	A tag rather than a service call, deliberately. The pools live in a table
	private to Spitter.lua and there is no sensible way for a second creature's
	module to ask that table a question — and there should not be one, because
	the next hazard will not be a Spitter's either. Anything that wants to be
	steered into wears this and needs to know nothing about who is steering.

	It is NOT a damage marker and nothing reads it to hurt anybody. The acid
	burns through its own sweep exactly as it always did; this only says "an
	infected would consider this a good place to leave you".
]]
InfectedConfig.HazardTag = "FL_InfectedHazard"

--[[
	── ROOM TO LEAP ────────────────────────────────────────────────────────────
	A Charger, a Hunter, a Jockey and a Tongue each have a distance they need for what they are
	feared for. Nearer than that they only clawed, for as long as somebody stood still, and players
	said of them that they "barely ever attack". So whoever of them is ready and too near goes back
	first, with its eyes on them, until it has its distance. With no room behind it, or once `Most`
	seconds are over, it goes for them from where it is. The warning before the attack is as long
	as ever. Off, they claw as they did. Specials/Support.makeRoom does it.

	`Claws` is how long it claws first, once it is ready, and `Alone` the same for somebody with
	nobody to pull it off them: with neither, rounds were about a wave shorter in 18 played alone.
]]
InfectedConfig.Near = table.freeze({
	Enabled = true,
	Most = 2, -- seconds
	Past = 3, -- studs further back than it needs, or a step after it would be too near again
	Pace = 0.85, -- of its walk
	Claws = 0.6, -- seconds
	Alone = 2,
})

InfectedConfig.Definitions = {

	--[[ The horde. Individually trivial and that is the design: a Common exists
	     to be deleted in one satisfying motion, forty times a minute. ]]
	[Enums.Infected.Common] = {
		id = Enums.Infected.Common,
		displayName = "Infected",
		health = 50,
		isBoss = false,
		isSpecial = false,

		walkSpeed = 9,
		runSpeed = 21,
		sprintChance = 0.75,
		turnSpeed = 540,
		jumpPower = 32,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 0.0,
		burnDamagePerSecond = 25,

		attack = { damage = 4, range = 6.5, cooldown = 0.9, windup = 0.22 },

		sightRange = 190,
		hearingRange = 320,
		loseInterestTime = 6,

		spawnCost = 1,
		maxAlive = 60,

		bodyColor = Color3.fromRGB(112, 118, 96),
		accentColor = Color3.fromRGB(78, 46, 42),
		scale = 1.0,
		outlineColor = Color3.fromRGB(214, 62, 48),

		--[[
			200, and it was 45 — which against 50 health did not mean "past which
			the body comes apart" but "any headshot at all".

			The arithmetic nobody did: a head hit is multiplied by four, so any gun
			doing 24 or more puts 96+ into a 50-health Common and overkills by 46.
			That is 24 of the 35 weapons in the roster, including the UMP-45 the
			game hands every player at spawn — everything from an assault rifle
			upward, both big pistols, and all five melee weapons. Only the SMGs,
			the small pistols and the shotguns (whose pellets were then counted
			one at a time) fell short. A blast is counted whole now (see
			DamageService), so a shotgun blast with a pellet or two in the head
			can pass 200 as well, and that decides nothing: inside
			ShotgunGibRange it bursts on its score anyway, and from there out no
			blast may burst a body that can lose a limb (GoreConfig.Scoring).

			gibThreshold is a SUFFICIENT condition rather than an extra gate, and a
			burst took the body away with it then. So the ordinary kill in this game — a
			headshot on a Common, with the gun it starts you with — never left
			anything behind, and the 35-second protected corpse a headshot is
			supposed to EARN had never once been created. Two features pointed at
			the same moment and this one silently won.

			200 sits in the gap between what the heaviest scoped rifle delivers to
			a head (158) and what a magnum does (210), and neither of them asks
			this gate any more: a bullet through the head takes the head off and
			leaves the body, however hard it hit (GoreConfig.Scoring,
			BulletHeadshotsNeverGib), and no bullet overkills a Common by 200
			anywhere else. What is left to it is the bat, the pipe and the fire
			axe, whose whole identity is that the target stops being a shape, and
			a close shotgun blast.

			It is a much bigger multiple of health than any other kind's, and that
			is not an inconsistency to tidy up: the Common is the only body small
			enough that one hit can overkill it several times over, and it is the
			one every other number in this file was never tested against.
		]]
		gibThreshold = 200,
		dismemberable = true,
		--[[ 35, up from 22. The number is the one asked for, but the reason it
		     was reachable is GoreService freezing a corpse once it settles: a
		     ragdoll that has stopped moving is anchored and stops being a
		     simulation, so keeping it costs draw calls rather than physics. ]]
		corpseLifetime = 35,
	},

	--[[ Pounces from above and pins one survivor, dealing steady damage until a
	     teammate shoves or shoots it off. Punishes the player who walks alone. ]]
	[Enums.Infected.Hunter] = {
		id = Enums.Infected.Hunter,
		displayName = "Hunter",
		health = 300,
		isBoss = false,
		isSpecial = true,

		walkSpeed = 14,
		runSpeed = 30,
		sprintChance = 1.0,
		turnSpeed = 720,
		jumpPower = 60, -- over what is in its way; the pounce has a climb of its own

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 0.25,
		burnDamagePerSecond = 30,

		attack = { damage = 4, range = 5, cooldown = 0.55, windup = 0.1 },

		sightRange = 320,
		hearingRange = 400,
		loseInterestTime = 12,

		spawnCost = 24,
		maxAlive = 2,

		bodyColor = Color3.fromRGB(64, 68, 74),
		accentColor = Color3.fromRGB(34, 36, 40),
		scale = 1.0,
		outlineColor = Color3.fromRGB(126, 84, 214),

		gibThreshold = 140,
		dismemberable = true,
		corpseLifetime = 30,
	},

	--[[ Reaches out from long range, drags a survivor away from the group, and
	     chokes them. The counter is cutting the tongue — so it wants to be shot
	     the moment you hear it cough. ]]

	--[[ Leaps onto a survivor's back and STEERS them — away from the team, off a
	     ledge, into a Witch. The damage is trivial; the danger is entirely that
	     you are no longer the one deciding where you go. Cackles constantly while
	     riding, which is how the rest of the team finds the victim. ]]
	[Enums.Infected.Jockey] = {
		id = Enums.Infected.Jockey,
		displayName = "Jockey",
		health = 325,
		isBoss = false,
		isSpecial = true,

		walkSpeed = 15,
		runSpeed = 28,
		sprintChance = 1.0,
		turnSpeed = 720,
		jumpPower = 48,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 0.15,
		burnDamagePerSecond = 30,

		attack = { damage = 2, range = 5, cooldown = 0.7, windup = 0.1 },

		sightRange = 300,
		hearingRange = 380,
		loseInterestTime = 12,

		spawnCost = 22,
		maxAlive = 2,

		bodyColor = Color3.fromRGB(92, 74, 64),
		accentColor = Color3.fromRGB(58, 46, 40),
		scale = 0.82,
		outlineColor = Color3.fromRGB(196, 132, 224),

		gibThreshold = 140,
		dismemberable = true,
		corpseLifetime = 28,
	},

	--[[ Commits to a straight-line charge at speed and takes whoever it reaches
	     off their feet, scattering everyone else in the lane. Deliberately clumsy
	     to turn, so a charge CAN be dodged — the wind-up bellow is the tell, and
	     making that dodge is the most satisfying thing a survivor does. ]]
	[Enums.Infected.Charger] = {
		id = Enums.Infected.Charger,
		displayName = "Charger",
		health = 500,
		isBoss = false,
		isSpecial = true,

		walkSpeed = 13,
		runSpeed = 24, -- how it stalks: faster than a survivor who walks, slower than one who sprints
		chargeSpeed = 52, -- the charge and nothing else; terrifying in a corridor
		playedSpeed = 44, -- a player's own Charger, which has no brain to close the distance for it
		sprintChance = 1.0,
		turnSpeed = 150, -- in the wind-up; once it runs it hardly turns (Specials/Charger)
		jumpPower = 30,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 0.7,
		burnDamagePerSecond = 30,

		attack = { damage = 6, range = 7, cooldown = 1.1, windup = 0.3 },

		sightRange = 340,
		hearingRange = 360,
		loseInterestTime = 12,

		spawnCost = 28,
		maxAlive = 2,

		bodyColor = Color3.fromRGB(118, 92, 74),
		accentColor = Color3.fromRGB(82, 62, 48),
		scale = 1.25,
		outlineColor = Color3.fromRGB(226, 132, 48),

		gibThreshold = 260,
		dismemberable = true,
		corpseLifetime = 36,
	},

	--[[
		Tongue — the Smoker, renamed because Roblox's filter eats the word.

		It never comes to you. It finds a sightline from sixty studs away, drags
		one survivor out of the group, and the only counter is a teammate: the
		victim cannot free themselves and everyone knows it. That is the whole
		design, and the numbers protect it — low health because it must die the
		moment it is found, and a sight range far beyond its pull so it can pick
		its spot before anyone can answer.

		Slow on the ground. A Tongue that can also chase is a Tongue with no
		weakness, and the tell is that you have time to find it.
	]]
	[Enums.Infected.Tongue] = {
		id = Enums.Infected.Tongue,
		displayName = "Tongue",
		health = 250,
		isBoss = false,
		isSpecial = true,

		walkSpeed = 11,
		runSpeed = 15,
		sprintChance = 0.2,
		turnSpeed = 200,
		jumpPower = 32,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 0.15,
		burnDamagePerSecond = 34,

		-- The constrict, once a victim is reeled in. Low and relentless rather
		-- than spiky: the threat is the isolation, not the damage.
		attack = { damage = 2, range = 6, cooldown = 0.8, windup = 0.15 },

		sightRange = 420,
		hearingRange = 300,
		loseInterestTime = 14,

		spawnCost = 26,
		maxAlive = 2,

		bodyColor = Color3.fromRGB(84, 104, 62),
		accentColor = Color3.fromRGB(56, 70, 42),
		scale = 1.1,
		outlineColor = Color3.fromRGB(150, 196, 84),

		gibThreshold = 170,
		dismemberable = true,
		corpseLifetime = 32,
	},

	--[[
		Boomer — deals almost no damage and decides more fights than anything
		except the Tank.

		What it does is take away your VISION and hand your position to the
		horde, and it does it by dying. That inversion is the joke and the whole
		of the design: killing a Boomer badly is worse than not killing it, so
		the correct answer is to back up first and shoot it second, which is
		exactly the discipline a co-op zombie game wants to teach.

		Fat, slow, and fragile. It only has to get close once.
	]]
	[Enums.Infected.Boomer] = {
		id = Enums.Infected.Boomer,
		displayName = "Boomer",
		health = 125,
		isBoss = false,
		isSpecial = true,

		walkSpeed = 9,
		runSpeed = 17,
		sprintChance = 0.1,
		turnSpeed = 150,
		jumpPower = 20,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 0.0, -- shoves off trivially; that IS the counter
		burnDamagePerSecond = 40,

		-- The vomit itself does no damage. This is the slap it throws if you let
		-- it reach you, which should sting and never kill.
		attack = { damage = 3, range = 6, cooldown = 1.0, windup = 0.25 },

		sightRange = 240,
		hearingRange = 260,
		loseInterestTime = 10,

		spawnCost = 22,
		maxAlive = 2,

		bodyColor = Color3.fromRGB(126, 122, 74),
		accentColor = Color3.fromRGB(88, 86, 50),
		scale = 1.35,
		outlineColor = Color3.fromRGB(198, 202, 96),

		--[[ Comes apart at the slightest provocation, and dismemberable is false
		     on purpose: a Boomer is one balloon, and taking an arm off it instead
		     of bursting it is the wrong read every time.

		     Any kill at all, so the threshold is 0. It was 40, and a rifle
		     round is not 40 past the end of a Boomer very often: shot dead with
		     an AKM it mostly fell over whole, with its bile going up round a
		     body that had not burst. Fire is the one exception, and still burns
		     it.

		     It could not pop at all until `gibbable` existed: GoreService read
		     the single flag as "this body cannot come apart" and returned
		     before either gate. ]]
		gibThreshold = 0,
		dismemberable = false,
		gibbable = true,
		corpseLifetime = 20,
	},

	--[[
		Spitter — the only infected that attacks the FLOOR.

		Everything else in this game threatens a body. The Spitter threatens a
		place, which is what makes it the answer to a team that has found a
		corner and stopped moving: the acid does not care how good your aim is,
		it cares that you are standing still.

		The lowest health in the roster after the Boomer, and the longest range
		of anything that is not the Tongue. It is meant to spit and retreat, and
		to be punished the moment somebody turns around.
	]]
	[Enums.Infected.Spitter] = {
		id = Enums.Infected.Spitter,
		displayName = "Spitter",
		health = 130,
		isBoss = false,
		isSpecial = true,

		walkSpeed = 14,
		runSpeed = 26, -- runs AWAY well; that is what the speed is for
		sprintChance = 0.7,
		turnSpeed = 220,
		jumpPower = 34,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 0.0,
		burnDamagePerSecond = 34,

		-- Its melee is an afterthought. The acid is the weapon and it lives in
		-- the Spitter module, not here, because a pool is not an attack on a body.
		attack = { damage = 4, range = 6, cooldown = 0.9, windup = 0.2 },

		sightRange = 380,
		hearingRange = 280,
		loseInterestTime = 12,

		spawnCost = 24,
		maxAlive = 2,

		bodyColor = Color3.fromRGB(96, 116, 66),
		accentColor = Color3.fromRGB(140, 168, 58),
		scale = 1.05,
		outlineColor = Color3.fromRGB(176, 214, 72),

		gibThreshold = 60,
		dismemberable = true,
		corpseLifetime = 26,
	},

	--[[ Not the Left 4 Dead witch. She sits and cries until something disturbs
	     her (Specials/Witch says what, and how near; sightRange is only for the
	     hunt), and then she does two things at once: she SUMMONS, dragging every
	     Common within earshot toward the team, and she HUNTS the survivor who
	     woke her, faster than any of them can run.

	     That combination is why she is a boss rather than a hazard. Ignoring her
	     is no longer free, because the horde she calls arrives whether you engage
	     or not — but fighting her means fighting that horde at the same time. ]]
	[Enums.Infected.Witch] = {
		id = Enums.Infected.Witch,
		displayName = "Witch",
		health = 1000,
		isBoss = true,
		isSpecial = true,

		walkSpeed = 5,
		runSpeed = 30, -- faster than a sprinting survivor, but catchable-ish
		sprintChance = 1.0,
		turnSpeed = 420,
		jumpPower = 34,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 1.0,
		burnDamagePerSecond = 45,

		attack = { damage = 45, range = 7.5, cooldown = 1.4, windup = 0.25 },

		sightRange = 220,
		hearingRange = 260,
		loseInterestTime = 25,

		spawnCost = 60,
		--[[ Two: wave 11 can roll a Witch while the wave-8 one is still sitting
		     where the team walked around her, and at one the announced Witch
		     never came. ]]
		maxAlive = 2,

		bodyColor = Color3.fromRGB(196, 188, 176),
		accentColor = Color3.fromRGB(128, 42, 48),
		scale = 1.05,
		outlineColor = Color3.fromRGB(236, 96, 128),

		gibThreshold = 600,
		dismemberable = true,
		corpseLifetime = 45,
	},

	[Enums.Infected.Tank] = {
		id = Enums.Infected.Tank,
		displayName = "Tank",
		health = 4000,
		isBoss = true,
		isSpecial = true,

		walkSpeed = 16,
		runSpeed = 24,
		sprintChance = 1.0,
		turnSpeed = 150,
		jumpPower = 40,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 1.0,
		--[[ Fire is still the answer to a Tank, and no longer all of it. It never went out, so one
		     bottle had any Tank down in 27 seconds by itself, whatever his health was, and in half of
		     that with a team shooting. Now each second is a fiftieth of him, and he burns for as long
		     as he stands in it and eight seconds more: a bottle he runs through takes a fifth of him,
		     one he is held in for all of its 22 seconds six tenths. ]]
		burnDamagePerSecond = 80,
		burnSeconds = 8,

		attack = { damage = 24, range = 11, cooldown = 1.4, windup = 0.4 },

		sightRange = 500,
		hearingRange = 600,
		loseInterestTime = 25,

		spawnCost = 100,
		--[[ Three, which is exactly what GameModeConfig's pack roll can ask for on
		     a full team and not one more. A ceiling under that makes a boss the
		     wave announced silently fail to arrive, which is the exact failure
		     this number was raised to fix the first time.

		     Nothing else competes for the three. The Director's own flow schedule
		     refuses to walk a Tank in while ANY Tank is alive, so a wave's pack
		     never has to share the ceiling with it. And it is a ceiling, not a
		     target: the roll decides how many actually come, and under three
		     survivors it never fires at all. ]]
		maxAlive = 3,

		bodyColor = Color3.fromRGB(126, 98, 82),
		accentColor = Color3.fromRGB(88, 62, 52),
		scale = 2.35,
		legRadius = 2.4,
		standDistance = 7,
		outlineColor = Color3.fromRGB(232, 48, 32),

		gibThreshold = 2000,
		dismemberable = false, -- a Tank falls in one piece; it earned that
		gibbable = false, -- and that means neither limbs nor chunks. See the Boomer.
		corpseLifetime = 60,
	},

	--[[
		METALLIC — the thing above a Tank.

		A Tank is a body that got bigger. This is not a body: it is machinery on
		two drills, and every number here is chosen so it plays differently rather
		than harder. Bigger health and bigger damage on the same fight would just
		be a longer Tank, which is the one thing a second boss must not be.

		── WHAT MAKES IT A DIFFERENT FIGHT ─────────────────────────────────────
		SLOWER THAN A TANK, and that is deliberate. A Tank cannot be outrun by
		anybody who stops to shoot, which forces the team to move as one and fire
		in turns. This one CAN be walked away from — and then it closes the
		distance in one committed line (see Specials/Metallic: the drill charge),
		so the answer is not distance, it is not being in the lane. A team that
		learns to sidestep beats it; a team that backs up in a straight corridor
		does not.

		FIRE IS NOT THE ANSWER. burnDamagePerSecond is 25 against the Tank's 80,
		and that is the single most important number on this table. Fire is the
		Tank's counter and every team learns it; meeting the next boss with the
		same molotov and watching it walk through the flames is what tells them
		this is a different problem. What it is weak to instead is the window
		after its own charge — see the overheat in Specials/Metallic — which is
		earned rather than bought.

		HEALTH IS ONLY HALF AGAIN A TANK'S, not double. The fight is longer than a
		Tank's because of the phases, not because of the bar; 8000 would be four
		minutes of shooting the same silhouette.
	]]
	[Enums.Infected.Metallic] = {
		id = Enums.Infected.Metallic,
		displayName = "Metallic",
		--[[ Their folder, which holds a rig called "Metallic". See modelFolder in
		     the type above. ]]
		modelFolder = "Metallic Boss",
		health = 6000,
		isBoss = true,
		isSpecial = true,

		--[[ Walks slower than a survivor and runs slower than a Tank. The charge
		     is what closes distance, so the base speed is allowed to be honest
		     about how heavy it is. ]]
		walkSpeed = 13,
		runSpeed = 19,
		sprintChance = 1.0,
		--[[ Half a Tank's turn rate. It cannot follow somebody circling it, which
		     is exactly the counterplay the fight is built around. ]]
		turnSpeed = 75,
		jumpPower = 0,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 1.0,
		burnDamagePerSecond = 25,

		--[[ Drills, not fists: less per hit than a Tank's swing and far more
		     often, so standing in front of it is a mistake that compounds rather
		     than one that throws you clear. ]]
		attack = { damage = 16, range = 12, cooldown = 0.75, windup = 0.3 },

		sightRange = 500,
		hearingRange = 600,
		loseInterestTime = 25,

		spawnCost = 160,
		--[[ One. There is no arrangement of a map or a team where two of these at
		     once is a fight rather than a formality. ]]
		maxAlive = 1,

		bodyColor = Color3.fromRGB(104, 108, 116),
		accentColor = Color3.fromRGB(58, 62, 68),
		--[[ Solved backwards from targetHeight, not chosen: the grey-box
		     proportions add up to 5.70 studs unscaled, and 5.70 x 2.98 is 17.0.
		     This number only ever builds the fallback rig, and the two are kept
		     in agreement so a grey-boxed Metallic is the same size as the real
		     one. Change targetHeight and this has to be re-solved. ]]
		scale = 2.98,
		legRadius = 2.6,
		standDistance = 8,
		--[[
			Seventeen studs, and the number it is measured against is a Tank.

			This was 14 for a while, on the reasoning that a Tank stands about
			10.6 so 14 is a third taller. That 10.6 was wrong, and wrong in a way
			worth writing down: it was the height of the GREY-BOX Tank, the
			fallback rig this file builds out of parts when nothing is supplied.
			The shipped game has never used it. A real Tank is an artist's rig
			and boots at 13.6 studs — so the Metallic at 14 was x1.03 of a Tank,
			which is to say the same size, and the one thing this creature has to
			do at a glance is not be a Tank.

			Seventeen is x1.25 of a measured Tank: unmistakable down a street,
			and every map is already laid out to pass a Tank with room. It is
			also under the boot-time ceiling in PlaceholderFactory, which is
			1.35x whatever the Tank actually measures.

			An Apex is a Tank's height whatever its tier says, because the x1.12
			it asks for is applied through Humanoid scale values the asset
			pipeline has already stripped — so it does not move this number.

			It is a HEIGHT rather than a multiplier because the rig is supplied.
			An artist asked for a giant mecho zombie and will build one at
			whatever size seemed right; multiplying that by anything is a guess
			about their units, and this is not a number worth guessing.
		]]
		targetHeight = 17,
		outlineColor = Color3.fromRGB(255, 154, 42),

		gibThreshold = 4000,
		dismemberable = false,
		gibbable = false, -- a machine does not burst either. See the Boomer.
		corpseLifetime = 60,
	},

	--[[
		── THE BACTERIA MONSTER ─────────────────────────────────────────────────
		The Backrooms' finale, and the first creature in the roster that belongs
		to one map. See MapConfig.finaleBoss.

		── THE ANSWER IT ATTACKS ───────────────────────────────────────────────
		The other three bosses each take away one habit. The Tank says keep
		moving; the Witch says do not make noise; the Metallic says read the
		arena rather than the boss. None of them touches the thing every team
		actually does, on every map, in every fight: pick a room, cover the one
		door, and focus fire.

		This one takes the room.

		It is SLOW and it never charges, never leaps, never closes a gap you did
		not give it. You can walk away from it whenever you like. What you cannot
		do is stand anywhere — because the ground it walks on, and more
		importantly the ground it is SHOT FROM, starts to grow. See
		Specials/BacteriaMonster: the harder a team holds a firing position, the
		faster that position rots underneath them.

		The Backrooms is the one map where that is a real problem rather than an
		inconvenience. Identical rooms, no landmarks, nothing to navigate by — so
		being forced to relocate mid-fight costs a team something everywhere else
		would not.

		── AND FIRE IS THE ANSWER AGAIN ────────────────────────────────────────
		A second of fire is a fiftieth of him, as it is of a Tank, where a Metallic
		loses a part in 240. That is deliberate symmetry: the Metallic exists partly
		to take the molotov away from a team that opens every boss fight with one,
		and this thing hands it straight back. While it burns it also stops
		seeding — see the module — so fire both hurts it and stops the floor
		spreading, which is the cleanest possible way to say "this is the answer"
		without a tutorial. It goes out like a Tank's does (burnSeconds): one
		bottle is a breath for the team and not the end of him.

		── HEALTH IS LOW, ON PURPOSE ───────────────────────────────────────────
		Three thousand, under a Tank's four and half a Metallic's six. It is not
		a bullet sponge; it is a TIMER on wherever the team is standing. Giving it
		Metallic health would mean a fight long enough to infest the whole floor,
		which is not pressure, it is a wipe with extra steps.
	]]
	[Enums.Infected.BacteriaMonster] = {
		id = Enums.Infected.BacteriaMonster,
		displayName = "Bacteria Monster",
		--[[ Their folder, which holds a rig of the same name. ]]
		modelFolder = "Bacteria Monster",
		health = 3000,
		isBoss = true,
		isSpecial = true,

		--[[ Slower than a survivor walks, and it never runs. Everything about
		     this creature is built on being escapable: the threat is the ground
		     it leaves behind, and a boss that could also catch you would be
		     asking the team to solve two problems with one set of legs. ]]
		walkSpeed = 11,
		runSpeed = 11,
		sprintChance = 0,
		--[[ Turns freely. It has no dodge to punish and nothing to sidestep, so
		     the Metallic's blind spot would be a free win rather than a
		     mechanic. ]]
		turnSpeed = 180,
		jumpPower = 0,

		headshotAlwaysKills = false,
		damageResistance = 1.0,
		stumbleResistance = 1.0,
		--[[ The point of the fight: while he burns he seeds nothing. As much of him a second as of a
		     Tank, and it goes out the same way. ]]
		burnDamagePerSecond = 60,
		burnSeconds = 8,

		--[[ It barely swings. Getting hit by this thing means you let a creature
		     that moves at eleven studs a second walk into you, which is a mistake
		     the game should charge for once rather than delete you over — the
		     colonies are where its damage actually lives.

		     The tips of its claws come down six and a half studs ahead of it. From
		     further than eight it struck at the air in front of somebody, and hurt them. ]]
		attack = { damage = 14, range = 8, cooldown = 1.1, windup = 0.35 },

		sightRange = 500,
		hearingRange = 600,
		--[[ It never loses interest. A creature you are supposed to walk away
		     from has to keep following, or walking away solves it. ]]
		loseInterestTime = 900,

		spawnCost = 150,
		maxAlive = 1,

		--[[ Sickly, wet and pale. It has to read as a growth rather than as a
		     corpse at a glance, because the floor it leaves behind is the same
		     colour and the player has to connect the two without being told. ]]
		bodyColor = Color3.fromRGB(178, 190, 128),
		accentColor = Color3.fromRGB(120, 140, 74),
		--[[ Solved backwards from targetHeight the way the Metallic's is: the
		     grey-box proportions add up to 5.70 studs, and 5.70 x 2.11 is 12.0.
		     Only ever builds the fallback rig. ]]
		scale = 2.11,
		legRadius = 2,
		standDistance = 6,
		--[[ Twelve studs — under a Tank's measured 13.6, which is the only size
		     statement worth making about it. It is not the biggest thing on the
		     map and it should not look like it is: what makes it a boss is what
		     it does to the floor, and a silhouette that promised a Tank fight
		     would teach the wrong lesson before the first shot. ]]
		targetHeight = 12,
		outlineColor = Color3.fromRGB(154, 214, 92),

		gibThreshold = 2200,
		dismemberable = false,
		--[[ It bursts. A thing made of growth coming apart is the one death in
		     the roster where the gore is telling the truth about the creature. ]]
		gibbable = true,
		corpseLifetime = 45,
	},
} :: { [string]: InfectedDefinition }

--[[ How fast every kind moves, against the speeds written above: one number for
     all of them. A little under 1 since the first two people to play together found
     them a little too fast. A Common still runs down anybody who only walks, and
     sprinting still leaves it behind (GameConfig.Survivor). ]]
InfectedConfig.Pace = 0.92

for _, definition in InfectedConfig.Definitions do
	definition.walkSpeed *= InfectedConfig.Pace
	definition.runSpeed *= InfectedConfig.Pace
	if definition.chargeSpeed then
		definition.chargeSpeed *= InfectedConfig.Pace
	end
	if definition.playedSpeed then
		definition.playedSpeed *= InfectedConfig.Pace
	end
end

--[[
	── COMMON TIERS ────────────────────────────────────────────────────────────
	Not every Common is the same Common.

	The horde is one archetype with many MODELS, picked at random per body so a
	wave reads as a crowd rather than a clone army. Some of those models are
	obviously tougher than the rest — riot gear, body armour, a helmet — and a
	player who shoots one and watches it die like a shirtless shambler learns
	that the art is decoration. Making the armoured ones actually harder is what
	turns a variant list into information.

	Tiers are keyed by the TRAILING NUMBER in the model's name, because that is
	the one thing a folder of variants reliably has: "24", "Common24",
	"Common 24" and "Infected_24" all resolve to 24. A model whose name has no
	number in it is a regular, which is the safe default — a new model dropped in
	is never accidentally a mini-boss.

	The bands and what they mean:
	  *  1–23  regular. The baseline the whole game is tuned against.
	  * 28–34  reinforced. Noticeably harder than a regular, clearly softer than
	           police. These are the ones that make you stop spraying.
	  * 24–27  police. The hardest thing in the horde that is not a special:
	           three shots rather than one, and a hit that actually hurts.

	Scales rather than absolute numbers, so retuning the Common retunes all
	three and they can never drift apart. Damage is applied to `attack.damage`
	per body by InfectedService, health to MaxHealth.
]]
export type CommonTier = {
	id: string,
	displayName: string,
	from: number,
	to: number,
	health: number, -- multiplier on Common health
	damage: number, -- multiplier on Common attack damage
	outlineColor: Color3,
}

InfectedConfig.CommonTiers = table.freeze({
	table.freeze({
		id = "Reinforced",
		displayName = "Reinforced Infected",
		from = 28,
		to = 34,
		health = 2.0, -- 100 hp
		damage = 1.4, -- 5.6
		outlineColor = Color3.fromRGB(214, 176, 96),
	}),
	table.freeze({
		id = "Police",
		displayName = "Riot Infected",
		from = 24,
		to = 27,
		health = 3.2, -- 160 hp
		damage = 1.85, -- 7.4
		outlineColor = Color3.fromRGB(120, 168, 226),
	}),
}) :: { CommonTier }

--[[
	── ELITE TIERS ─────────────────────────────────────────────────────────────

	A modifier applied to a SPECIFIC spawn rather than to a kind. Same creature,
	same silhouette, same tells, same counters — more of it.

	The finale is the only user and the Apex Tank is the only tier. Wave 15 asks
	for a Tank the way waves 5 and 11 do, and passes `bossTier = "Apex"`
	alongside; DirectorService carries that through its placement queue and
	InfectedService applies it at spawn.

	── WHY A MODIFIER AND NOT A NEW KIND ───────────────────────────────────────
	A second Tank archetype would need its own rig, its own animations, its own
	Versus class row, its own audio and its own place in every table keyed by
	Enums.Infected. All of that to end up with a creature that does what a Tank
	does. The thing that makes a finale boss a boss is that the answer you spent
	the round learning stops being enough — you already know to spread out, to
	keep it off the person reviving, to not stand where it can reach; it just
	takes four times as long and you have four times as long to make a mistake.

	── WHY THE NUMBERS ARE WHAT THEY ARE ───────────────────────────────────────
	Health 3.0 puts it at 12,000, of which four usual survivors get 7,200 (every boss has a
	share of it by how many are playing: GameModeConfig.bossScale). This is a
	ninety-second fight inside a 130-second wave, which leaves room to lose people
	and still finish it, and no room at all to be careless.

	Damage 1.35 is 32 a hit rather than 24. Deliberately restrained: a survivor
	has 100 health, so an ordinary Tank needs five hits and this one needs four.
	Doubling it would have made the difference "you die instantly" rather than
	"you have less time than you thought", and instant death is not difficulty.

	Scale 1.12 is the only thing you can see across a street. Big enough to read
	as different, small enough that it still fits through the doors a Tank has to
	fit through — the rigs are scaled by RigUtil and a boss wedged in a doorway
	is a boss the team beats by standing still.
]]
--[[
	The bosses a team has to STAND AND FIGHT, as opposed to the one it can walk
	around.

	All three of Witch, Tank and Metallic set `isBoss`, and for most purposes
	that is the right question. This is the other one, and enough places need it
	that it belongs here rather than being spelled out again in each: the Tank
	and the Metallic are fights, and the Witch is a hazard you are supposed to
	tiptoe past.

	It decides who gets a health bar — put one over the Witch and a team starts
	shooting her to watch it move, which is the opposite of the whole idea — and
	it decides whether an arrival pushes the Director to its peak pacing state,
	because a hazard the team chooses to avoid has not raised the pressure.
]]
InfectedConfig.PeakBosses = table.freeze({
	[Enums.Infected.Tank] = true,
	[Enums.Infected.Metallic] = true,
	--[[ A fight, not a hazard. It is slow and escapable, which sounds like the
	     Witch's category and is the opposite of it: the Witch is avoidable and
	     this thing follows you until one of you is dead. The pressure it applies
	     is real and the Director should be at its peak for it. ]]
	[Enums.Infected.BacteriaMonster] = true,
})

export type EliteTier = {
	id: string,
	--[[ A PREFIX, not a name. It used to be "Apex Tank" because the finale was
	     the only user; other kinds can carry a tier too (a pool substitute, a
	     Harbinger), and a creature announced under another's name is a callout
	     that gets somebody killed. Composed with the kind's own displayName at
	     every read. ]]
	titlePrefix: string,
	health: number, -- multiplier on the kind's health
	damage: number, -- multiplier on the kind's attack damage
	--[[
		── INERT. READ THIS BEFORE TRUSTING IT ─────────────────────────────────
		It has exactly one consumer — InfectedService's spawn-time
		RigUtil.scaleRig — and that call is a NO-OP on every infected rig in the
		game. PlaceholderFactory says so itself, in a contract note: a grey-box
		Humanoid is built carrying no BodyHeightScale/BodyWidthScale/
		BodyDepthScale/HeadScale NumberValues, and adoptRig DESTROYS those values
		on a supplied rig before scaling its geometry. Scale is baked once at
		build time and never applied again downstream, deliberately, so it cannot
		be applied twice.

		So an Apex Tank has always been exactly the size of a plain Tank, and a
		Harbinger is exactly the size of whatever it is a Harbinger of. The field
		reads like a promise and is not one.

		── AND DO NOT "FIX" IT WITHOUT READING THIS PARAGRAPH ──────────────────
		Making it work needs a geometric rescale of the cloned rig at spawn time,
		because the templates are prepared once and cloned per spawn — baking an
		elite multiplier into a template would resize every ordinary spawn of
		that kind too.

		That rescale would then produce a body SpawnPlacement has never heard of.
		It clears an opening using DirectorConfig.SpawnBodySize scaled by
		InfectedConfig's `scale` alone; it has no knowledge of elites at all. An
		Apex Tank made 12% wider than the doorway that was measured for it is the
		"boss that cannot follow anybody indoors" failure the factory's
		targetHeight note is written to prevent — a worse bug than the cosmetic
		one being fixed.

		Left in place rather than deleted because it is the correct field for a
		tier to declare and the pipeline may one day be able to honour it. It is
		documented as inert so that nobody reads a silhouette promise into it,
		and nobody turns it on without also teaching SpawnPlacement.
	]]
	scale: number,
	speed: number, -- multiplier on walk speed
	outlineColor: Color3,
}

InfectedConfig.EliteTiers = table.freeze({
	Apex = table.freeze({
		id = "Apex",
		titlePrefix = "Apex",
		health = 3.0,
		damage = 1.35,
		scale = 1.12,
		--[[ Not faster. A Tank is already the fastest thing in the game that can
		     one-shot you into the floor, and the counter to a Tank is running —
		     making an Apex outrun a survivor would delete the counter rather than
		     raise the bar. It gets health and reach; the team keeps its legs. ]]
		speed = 1.0,
		--[[ Hot magenta. It was vermillion, the same as survivor slot 4's
		     teammate outline, so through a wall an Apex Tank read as a friend.
		     Clear of every survivor colour, the plain Tank red and the items. ]]
		outlineColor = Color3.fromRGB(226, 44, 150),
	}),

	--[[
		── THE ONE MOST TEAMS WILL NEVER SEE ───────────────────────────────────
		A tier above Apex, for the rare finale. See GameModeConfig.RareFinale for
		when it is rolled and why the odds are what they are.

		It exists because the round's last wave has been the same two fights
		since the wave table was written — an Apex Tank or a plain Metallic, a
		coin flip — and a team that has played six rounds has seen both. The
		point of this one is not that it is harder. It is that it is UNEXPECTED,
		and a finale you cannot predict is worth more than a finale you can
		predict and lose to.

		── WHY IT IS A TIER AND NOT A NEW CREATURE ─────────────────────────────
		A fifth boss would need a rig, a brain module, its own tells and its own
		balance pass, and would be the fifth thing in this game that can kill a
		Tank's worth of health. A tier is none of that: it reuses the creature the
		map ends on anyway. That is a Tank, and in the Backrooms their own Bacteria
		Monster, who is never sent anywhere else.

		── THE NUMBERS, SOLVED AGAINST THE FINALE IT HAS TO BEAT ───────────────
		The thing this has to be measurably harder than is the Apex Tank, which
		is 4,000 at three times over, so 12,000 — the hardest ending this game
		currently ships and one a competent team beats inside wave 15's 130
		seconds.

		At 3.6 the two it can be land either side of that:

		    Harbinger Tank              4,000 x 3.6 = 14,400   1.2x an Apex Tank
		    Harbinger Bacteria Monster  3,000 x 3.6 = 10,800   0.9x, and 3.6x what he
		                                                       usually is in the Backrooms

		Twenty per cent over the current finale is the right size of step. It is
		felt immediately and it does not put the fight outside the clock, which
		matters more here than anywhere else in the game: wave 15 is the last
		wave, so a boss the team cannot finish in time does not escalate into
		anything — the round simply ends with it still standing, which is the one
		outcome that would make a rare event feel like a bug rather than a
		defeat.

		The Bacteria Monster coming in UNDER an Apex Tank is correct and not a
		shortfall. Its fight was never about the bar — see its own note, it is a
		timer on wherever the team is standing — and 3,000 is deliberately low so
		that it stays a fight about ground rather than health. Multiplying it to
		Tank parity would turn the one boss in the game that is not a bullet
		sponge into one.

		These are pre-crew numbers. GameModeConfig's headcount row scales boss
		health after this, so a duo meets less than half of them.

		SPEED IS 1.0, exactly as the Apex's is, and for the same reason written
		there: the counter to a Tank is running, and a boss that outruns a
		survivor deletes the counter instead of raising the bar. Every tier in
		this table is allowed health, damage and reach. None of them gets legs.

		Damage is 1.5 rather than the Apex's 1.35. A survivor has 100 health and
		a Tank's swing is 24, so an Apex hits for 32 and this hits for 36 — still
		three swings rather than two, which is the line that matters. Past 50 it
		would two-shot a healthy survivor and the fight would stop being about
		positioning.
	]]
	Harbinger = table.freeze({
		id = "Harbinger",
		--[[ Not "Apex Apex" and not a number. The word has to mean something on
		     its own the first time it is heard over a callout, because there is
		     no tutorial for a thing that turns up one round in six — "harbinger"
		     says arrival and says end, which is the whole of what the player
		     needs to take from it. ]]
		titlePrefix = "Harbinger",
		health = 3.6,
		damage = 1.5,
		--[[ Inert, like every other tier's. See the field. What separates this
		     from an ordinary body at a glance is its outline colour, its name on
		     the boss bar and the callout — not its silhouette. ]]
		scale = 1.18,
		speed = 1.0,
		--[[ Cold white-blue against the Apex's hot orange. Two elite tiers that
		     both glowed warm would be two versions of the same warning; this one
		     has to be legible as a DIFFERENT thing across a dark street, and the
		     only channel it has for that is its outline. ]]
		outlineColor = Color3.fromRGB(182, 226, 255),
	}),
}) :: { [string]: EliteTier }

--[[ An elite modifier by id, nil for an unknown one. Ids come out of wave
     definitions and off attributes, so an unknown one must be a no-op rather
     than an error: the worst outcome of a typo is an ordinary Tank. ]]
function InfectedConfig.elite(id: string?): EliteTier?
	if typeof(id) ~= "string" then
		return nil
	end
	return InfectedConfig.EliteTiers[id]
end

--[[ The number at the end of a variant's model name, or nil. Anchored to the
     END so "Common 24" reads 24 rather than finding some other digit earlier in
     the name — a folder called "Zombie2" full of models is not a folder of
     tier-2 bodies. ]]
local function variantNumber(name: string): number?
	local digits = string.match(name, "(%d+)%s*$")
	return if digits then tonumber(digits) else nil
end

--[[ The tier a Common variant belongs to, or nil for a regular.

     Only ever consulted for Commons. A special has one model and no tiers, and
     a special whose model happened to be called "Hunter24" must not quietly
     become a riot Hunter. ]]
function InfectedConfig.tierForVariant(kind: string, variantName: string?): CommonTier?
	if kind ~= Enums.Infected.Common or typeof(variantName) ~= "string" then
		return nil
	end
	local number = variantNumber(variantName)
	if not number then
		return nil
	end
	for _, tier in InfectedConfig.CommonTiers do
		if number >= tier.from and number <= tier.to then
			return tier
		end
	end
	return nil
end

--[[ Looks up an archetype, nil for an unknown id (ids arrive from attributes). ]]
function InfectedConfig.get(kind: string): InfectedDefinition?
	return InfectedConfig.Definitions[kind]
end

function InfectedConfig.all(): { [string]: InfectedDefinition }
	return InfectedConfig.Definitions
end

--[[ Every special the Director is allowed to spawn on its own, bosses excluded.
     Bosses are scheduled explicitly by flow distance, never by the spawn budget. ]]
function InfectedConfig.getSpecialIds(): { string }
	local ids = {}
	for id, definition in InfectedConfig.Definitions do
		if definition.isSpecial and not definition.isBoss then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

return InfectedConfig
