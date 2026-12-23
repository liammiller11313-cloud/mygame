--!strict
--[[
	GoreConfig — how bodies come apart.

	This is the payoff system. Everything else in the combat loop exists to lead
	up to the quarter-second after a trigger pull, and this file decides what
	happens in it.

	Three escalating outcomes, chosen by how much damage landed relative to what
	the target had left:

	  Clean kill   the body ragdolls, takes an impulse along the bullet, bleeds
	  Dismember    the struck limb detaches, spurts, and tumbles separately
	  Gib          the body bursts into its own head, arms, legs and trunk, and
	               they stay where they land

	The roll that picks between them is deliberately weighted toward the weapon
	that earned it: a point-blank shotgun blast should gib, a pistol round to the
	shin should not, and the player should be able to feel the difference without
	ever being told the rule.
]]

local Enums = require(script.Parent.Parent.Enums)

local GoreConfig = {}

GoreConfig.Enabled = true

--[[
	The gore roll:
	    score = overkillRatio * OverkillWeight
	          + weapon.gibPower * WeaponGibWeight
	          + regionBonus
	          + contactBonus        (added when the shot was inside ContactRange)

	and then these, in this order, the first that applies deciding:

	    fire              burns the body, which stays whole
	    an explosion      bursts it, a rocket's own direct hit included
	    a cutting weapon  takes the limb or the head it struck, when it scores
	                      DismemberScore (CUT_PRECEDENCE in GoreService: the
	                      machete, the knife, the M1A EBR, the M24 and the
	                      scoped Mk18)
	    gib               when score >= GibScore
	                      OR when overkill >= the kind's own gibThreshold,
	                      unless the kill HAS TO LEAVE A BODY (below)
	    dismember         when score + dismemberPower * 0.5 >= DismemberScore and
	                      the region is a limb or the head
	    otherwise         a clean ragdoll kill

	A kind's own flags stand over all of it but the fire (InfectedConfig's
	`dismemberable` and `gibbable`): a Tank neither bursts nor loses a limb,
	whatever hit it, and a Boomer may burst and never loses one.

	── THE KILLS THAT HAVE TO LEAVE A BODY ─────────────────────────────────────
	Two, and both beat the score AND the gibThreshold, on any body that can lose
	a limb:

	    A BULLET THROUGH THE HEAD, at any range and by any amount. It takes the
	    head off and leaves the rest lying (BulletHeadshotsNeverGib). A head hit
	    is four times the damage, so against a Common it fills the overkill term
	    by itself: an AKM at eight studs scored 1.19 and burst seven headshots in
	    nine in a playtest, and a .357 or an MK11 passed the Common's threshold of
	    200 across a street and burst every one.

	    A SHOTGUN BLAST FROM ShotgunGibRange OR FURTHER, wherever it hits. It
	    takes the limb that was struck, and from inside ContactRange an arm when
	    it was the chest. That line stood at ContactRange, 22 studs, while a burst
	    still hid the whole body and left a few chunks, and two people playing
	    together reported zombies that vanish. A burst leaves the body's own
	    pieces now (GoreConfig.Tear), and the line stands where a player is near
	    enough to see it happen.

	What may still burst a Common is then a short list, and each line of it is a
	choice the player made: a shotgun inside ShotgunGibRange, an explosion, a heavy
	melee weapon, the FlintLock anywhere but the head, and the .357 in an arm or
	a leg inside ContactRange. A SAVAGE enchantment bursts whatever it kills,
	headshots included, because that is what the book promises; DamageService
	applies it after this roll.

	── WHAT THE NUMBERS MEAN ───────────────────────────────────────────────────
	`overkillRatio` is (damage dealt - health remaining) / maxHealth, CAPPED at
	OverkillRatioCap. The cap is not defensive tidying and the second gate is not
	a footnote; between them they were most of what decided whether this game
	leaves a body, and leaving either out of this summary is how the Common spent
	months bursting on every headshot with nobody able to see why from here.

	For a shotgun, "damage dealt" is the WHOLE BLAST: every pellet of that one
	trigger pull that went into the body, the ones that landed after it died
	included, against the health it had when the blast began. DamageService adds
	them up (see its note on a shotgun blast). Counted one pellet at a time, as it
	used to be, the killing pellet overkilled a Common by 1 to 19 of its 50, and a
	point-blank chest blast scored like a graze: nine Tactical chest kills in ten
	fell over in one piece.

	A full blast fills this term (0.275), and from there gibPower decides, as
	the cap below intends. A full CHEST blast inside ShotgunGibRange scores
	0.275 + 0.75 * gibPower + 0.15 + 0.35, so it bursts only from a gibPower of
	0.5 up. The M1014 (0.45, a best of 1.11) and the DAO-12 (0.40, 1.08) were
	under that line and still left about nine point-blank chest kills in ten
	whole with the blast counted, so both are 0.55 now, the Tactical's. See
	their entries in WeaponConfig.

	The cap bounds this term and nothing else. The kind's own gibThreshold is
	weighed against the raw overkill, and for a shotgun that is the whole blast
	too. So inside ShotgunGibRange a blast bursts any kind it overkills by its
	threshold: a full-health Spitter (110 health, threshold 60) to any blast of
	170 or more.

	THE SECOND GATE IS SUFFICIENT ON ITS OWN. `overkill >= gibThreshold` bursts a
	body whatever the score says (short of the two kills above), which is what
	makes it possible to write "this kind always comes apart" for one archetype
	without touching the formula. It is also how a threshold set too low silently
	overrules every other input, so read a kind's gibThreshold against its HEALTH
	and against a four-times head multiplier before believing it means what it
	says.

	THE CAP EXISTS BECAUSE THE RATIO IS UNBOUNDED. A body small enough for one
	hit to overkill it several times over pins this term at its maximum for every
	kill, at which point it is not a term, it is a constant — and a large one,
	next to three others that total at most 1.5 for everything in the shop. See
	OverkillRatioCap.

	What it all adds up to: a point-blank shotgun blast should gib, a pistol
	round to the shin should not, a headshot or a machete should take the head
	off cleanly rather than burst anything, and the player should feel the
	difference without ever being told the rule.
]]
GoreConfig.Scoring = table.freeze({
	OverkillWeight = 0.55,

	--[[
		How much surplus damage is allowed to count, as a fraction of the body's
		own health.

		Without this the ratio is unbounded, and on the smallest body in the game
		it barely varied. A Common has 50 health and a head hit is multiplied by
		four, so a headshot from anything heavier than an SMG overkills it by 46
		to 330 — a ratio of 0.9 to 6.6, in a formula whose other three terms add
		up to at most 1.5. The overkill term stopped discriminating between a
		carbine and a sniper rifle and drowned them both, and the result was that
		ordinary rifle fire burst commons: the "I shoot them and they disappear"
		report, and the reason the 35-second protected corpse a headshot is
		supposed to earn had never once been created.

		Half. Surplus damage equal to half the body's health again is the most
		this term should ever be worth; past that, "very dead" and "extremely
		dead" are the same fact and the interesting question is what did it and
		from how far, which is what the other three terms are for. At 0.5 the
		overkill contributes at most 0.275 of the 1.15 a gib needs — about a
		quarter — so the WEAPON is finally the biggest single input to whether a
		body comes apart, which is what a gib system is for.

		It cannot make anything un-gibbable that was not already: gibThreshold is
		a separate and sufficient gate, and the only kinds that never burst are
		the two that say so — see `gibbable` on the Tank and the Metallic.

		Modelled across the whole roster (36 weapons x 4 regions x 2 ranges x 2
		remaining-health extremes), this and the Common's raised threshold
		together cut the Common's gib cases from 199 to 105 — a little under
		half — and moved every special by at most one case, because no special is
		small enough for the cap to bind.

		The two kills that have to leave a body took it the rest of the way.
		Counted again over the 34 guns the roll sees today (4 regions, 8 and 40
		studs, a body at full health and one on its last point), the Common's gib
		cases went from 105 of 544 to 63: every shotgun inside ContactRange (48),
		the FlintLock off the head (12), and the .357 in a limb at contact (3).
		Since ShotgunGibRange, the 48 are left only up close.
	]]
	OverkillRatioCap = 0.5,
	WeaponGibWeight = 0.75,
	ContactRange = 22,
	--[[ How near a shotgun blast has to be to burst a body that can lose a limb, in
	     studs. It was 6 for as long as a burst took the body away with it. ]]
	ShotgunGibRange = 10,
	ContactBonus = 0.35,

	GibScore = 1.15,
	DismemberScore = 0.45,

	RegionBonus = {
		[Enums.HitRegion.Head] = 0.40,
		[Enums.HitRegion.Torso] = 0.15,
		[Enums.HitRegion.Arm] = 0.25,
		[Enums.HitRegion.Leg] = 0.25,
	},

	-- An explosion always gibs whatever it kills, no roll required.
	ExplosiveAlwaysGibs = true,
	-- Fire never gibs; a burned body should stay recognisably a body.
	FireNeverGibs = true,
	--[[ The two kills that have to leave a body, on anything that can lose a
	     limb: see THE KILLS THAT HAVE TO LEAVE A BODY, above. False hands that
	     kill back to the score and the gibThreshold. ]]
	BulletHeadshotsNeverGib = true,
	ShotgunGibsOnlyUpClose = true, -- ShotgunGibRange, above
})

--[[ Which rig parts may be severed. Whatever hangs from one leaves with it, by the
     rig's own joints: blowing off an upper arm takes the whole arm, which is what a
     player expects and what looks right. ]]
GoreConfig.Dismemberment = table.freeze({
	Severable = {
		"Head",
		"LeftUpperArm",
		"LeftLowerArm",
		"LeftHand",
		"RightUpperArm",
		"RightLowerArm",
		"RightHand",
		"LeftUpperLeg",
		"LeftLowerLeg",
		"LeftFoot",
		"RightUpperLeg",
		"RightLowerLeg",
		"RightFoot",
		-- R6 equivalents
		"Left Arm",
		"Right Arm",
		"Left Leg",
		"Right Leg",
	},

	--[[
		How a limb leaves: at the weapon's knockback, held between the two impulses,
		in studs a second. Up takes that much, and Along and Aside are shares of it
		down the shot and out to the side of it, where the body does not fall on it.

		Low on purpose. It used to be thrown at up to 78 and an arm landed 34 studs
		away, where nobody saw it. On a rigid-body model an SMG's lands about five
		studs off and a shotgun's ten, and none past fifteen.

		There is no lifetime for it any more. It is part of its body, sleeve and
		all, and lies there for as long as the rest of it does.
	]]
	LimbImpulse = 16,
	LimbImpulseMax = 26,
	LimbUp = 1.0,
	LimbAlong = 0.45,
	LimbAside = 0.6,
	LimbSpin = 14,
})

--[[
	THE COLOR OF IT. One switch, for everything that comes out of a zombie: spray,
	mist, splats, pools, wounds, cut ends, meat, and the drops on the lens when one
	is killed in front of it. `palette()` is the only place that reads it, and no
	file that draws a zombie's blood has a red of its own.

	"Red" is blood as it is. "Green" is infected blood, the same shapes in a color no
	real blood has: Roblox's rating questions ask whether blood is realistic, and
	name an unnatural color as what makes it not so. Bone says whether a cut end
	shows one.

	A survivor's own blood (the lens when YOU are hit, UITheme.Color.Blood) is not a
	zombie's and stays red either way.
]]
GoreConfig.BloodStyle = "Red"

export type Palette = {
	Fresh: Color3, -- as it leaves the body
	Blood: Color3, -- a moment later, and what a pool is
	Dry: Color3,
	Soaked: Color3, -- the cloth round a wound
	Hole: Color3,
	Meat: Color3,
	Deep: Color3, -- the dark inside of a cut
	Fat: Color3,
	BoneColor: Color3,
	Mist: Color3, -- what hangs in the air. Lighter than blood, or it reads as smoke
	Pop: Color3, -- the flash of the hit itself
	Bone: boolean,
}

GoreConfig.Palettes = table.freeze({
	Red = table.freeze({
		Fresh = Color3.fromRGB(142, 12, 12),
		Blood = Color3.fromRGB(108, 12, 12),
		Dry = Color3.fromRGB(50, 10, 9),
		Soaked = Color3.fromRGB(58, 8, 9),
		Hole = Color3.fromRGB(22, 4, 5),
		Meat = Color3.fromRGB(128, 30, 28),
		Deep = Color3.fromRGB(64, 10, 12),
		Fat = Color3.fromRGB(176, 122, 88),
		BoneColor = Color3.fromRGB(222, 212, 188),
		Mist = Color3.fromRGB(168, 20, 20),
		Pop = Color3.fromRGB(214, 74, 62),
		Bone = true,
	}),
	--[[ Dark and dull, and it has to stay that. The bright, yellowish and glowing greens of
	     this game are a Spitter's acid, a split drum's pool and the Bacteria Monster's
	     growth, and somebody who has learned to jump over those must not have to jump
	     over this. ]]
	Green = table.freeze({
		Fresh = Color3.fromRGB(60, 86, 30),
		Blood = Color3.fromRGB(47, 67, 25),
		Dry = Color3.fromRGB(34, 48, 20),
		Soaked = Color3.fromRGB(24, 34, 15),
		Hole = Color3.fromRGB(10, 14, 7),
		Meat = Color3.fromRGB(74, 84, 44),
		Deep = Color3.fromRGB(33, 45, 21),
		Fat = Color3.fromRGB(114, 116, 82),
		BoneColor = Color3.fromRGB(214, 206, 184),
		Mist = Color3.fromRGB(76, 104, 42),
		Pop = Color3.fromRGB(110, 132, 74),
		Bone = true,
	}),
}) :: { [string]: Palette }

function GoreConfig.palette(): Palette
	return GoreConfig.Palettes[GoreConfig.BloodStyle] or GoreConfig.Palettes.Red
end

--[[
	The most any player may ask for with the GORE setting, whatever they pick:
	"Full", "Toned" (LOW: bodies come apart, less blood, no meat, wounds or bone) or
	"Clean" (OFF: no blood at all). For whoever answers the rating questions; the
	setting's own row stops offering what is over it.
]]
GoreConfig.Ceiling = "Full"

local CHOICES = table.freeze({ "OFF", "LOW", "FULL" })
local CEILINGS = table.freeze({ Clean = 1, Toned = 2, Full = 3 })

-- What the GORE setting comes to once the ceiling has had its say.
function GoreConfig.allowed(choice: string): string
	local most = CEILINGS[GoreConfig.Ceiling] or #CHOICES
	return CHOICES[math.min(table.find(CHOICES, choice) or most, most)]
end

-- And the choices its row has left, the most first.
function GoreConfig.choices(): { string }
	local list = {}
	for index = CEILINGS[GoreConfig.Ceiling] or #CHOICES, 1, -1 do
		table.insert(list, CHOICES[index])
	end
	return list
end

--[[
	What did it. GoreService names the cause of every kill and every hit, and this
	is what each one looks like, so that a body says what killed it.

	Power   0 to 1: how hard the blood is thrown. Harder is further, longer and
	        narrower, with more of it thrown ahead in drops.
	Size    how wide the wet middle of its splat is, in studs.
	Splats  how many it leaves, and Meat how many pieces a torn body throws, each on
	        a phone, a tablet and a computer.
	Spray   multiplies the particles of the hit.
	Wound   what is left in the skin: "Hole", "Slash", "Bruise", or "" for none; how
	        many, how wide, and how wide it is where it came out at the back (Exit).
	Torn    whether its cut ends have ragged edges. A blade's do not.
	Pool    how wide the pool under the body grows, in studs, before what came off.
]]
export type Cause = {
	Power: number,
	Size: number,
	Splats: { number },
	Meat: { number },
	Spray: number,
	Wound: string,
	Wounds: number,
	WoundSize: number,
	Exit: number,
	Torn: boolean,
	Pool: number,
}

local function cause(row: Cause): Cause
	return table.freeze(row)
end

GoreConfig.Cause = table.freeze({
	Small = cause({
		Power = 0.4,
		Size = 0.85,
		Splats = { 1, 1, 1 },
		Meat = { 1, 1, 2 },
		Spray = 0.8,
		Wound = "Hole",
		Wounds = 1,
		WoundSize = 0.27,
		Exit = 0,
		Torn = true,
		Pool = 3.7,
	}),
	Rifle = cause({
		Power = 0.9,
		Size = 1,
		Splats = { 1, 2, 3 },
		Meat = { 1, 2, 4 },
		Spray = 1.1,
		Wound = "Hole",
		Wounds = 1,
		WoundSize = 0.24,
		Exit = 0.55,
		Torn = true,
		Pool = 4,
	}),
	Shotgun = cause({
		Power = 0.85,
		Size = 1.7,
		Splats = { 1, 3, 6 },
		Meat = { 2, 4, 7 },
		Spray = 1.5,
		Wound = "Hole",
		Wounds = 5,
		WoundSize = 0.24,
		Exit = 0,
		Torn = true,
		Pool = 4.1,
	}),
	Blade = cause({
		Power = 0.95,
		Size = 1.1,
		Splats = { 1, 2, 3 },
		Meat = { 0, 1, 2 },
		Spray = 1,
		Wound = "Slash",
		Wounds = 1,
		WoundSize = 1.4,
		Exit = 0,
		Torn = false,
		Pool = 3.9,
	}),
	Blunt = cause({
		Power = 0.55,
		Size = 0.9,
		Splats = { 1, 1, 2 },
		Meat = { 1, 2, 3 },
		Spray = 0.8,
		Wound = "Bruise",
		Wounds = 1,
		WoundSize = 0.62,
		Exit = 0,
		Torn = true,
		Pool = 3.2,
	}),
	Explosion = cause({
		Power = 1,
		Size = 1.3,
		Splats = { 1, 2, 4 },
		Meat = { 2, 4, 6 },
		Spray = 1.4,
		Wound = "Hole",
		Wounds = 5,
		WoundSize = 0.22,
		Exit = 0,
		Torn = true,
		Pool = 2.6,
	}),
	-- No blood at all: what burned is black, and smokes (GoreConfig.Fire).
	Fire = cause({
		Power = 0,
		Size = 0,
		Splats = { 0, 0, 0 },
		Meat = { 0, 0, 0 },
		Spray = 1,
		Wound = "",
		Wounds = 0,
		WoundSize = 0,
		Exit = 0,
		Torn = false,
		Pool = 0,
	}),
	Other = cause({
		Power = 0.6,
		Size = 1,
		Splats = { 1, 1, 2 },
		Meat = { 1, 2, 3 },
		Spray = 1,
		Wound = "",
		Wounds = 0,
		WoundSize = 0,
		Exit = 0,
		Torn = true,
		Pool = 2.6,
	}),
}) :: { [string]: Cause }

-- What an explosion leaves on the ground under it, once a blast and not once a body.
GoreConfig.Scorch = table.freeze({
	Size = 5,
	Color = Color3.fromRGB(26, 24, 24),
})

--[[ A body fire killed. Skin, clothes, face and hair go toward Color over Seconds,
     in Steps and not every frame, because each step makes the engine draw the body
     anew; then it smokes. ]]
GoreConfig.Fire = table.freeze({
	Color = Color3.fromRGB(28, 24, 22),
	Share = 0.86,
	Seconds = 1.5,
	Steps = 5,
	SmokeSeconds = 4,
})

--[[
	Meat: the loose pieces a body throws when something comes off it. The pieces of
	the body itself, its head and limbs, are the server's; these are each screen's
	own, from the shared seed. CountMin and CountMax are the server's roll for a body
	that is torn apart, and each device throws no more of them than its cause allows.
]]
GoreConfig.Gibs = table.freeze({
	CountMin = 4,
	CountMax = 7,
	SizeMin = 0.34,
	SizeMax = 0.68,
	--[[ How long a piece lies there. The ring gives the oldest up first, so this only
	     decides it when nobody has been killed for a while. ]]
	Lifetime = 60,
	ImpulseMin = 14,
	ImpulseMax = 40,
	UpwardBias = 0.7,
	SpinMax = 18,
	-- Splinters of bone among the meat, where the palette shows bone.
	BoneShare = 0.2,
	-- How often a piece leaves a mark where it comes to rest.
	LandMarkChance = 0.6,
})

--[[ Blood. In the air in four layers that read at different distances: the pop of
     the hit, a spray, heavy drops, and a mist that hangs for an instant. Then on the
     world, where it stays: splats, what runs down from them, single drops, and the
     pool under the body. ]]
GoreConfig.Blood = table.freeze({
	-- For what is not drawn from the shapes, a pipe bomb's smoke among them.
	DarkColor = GoreConfig.palette().Dry,

	--[[ How much of a kill's spray leaves by the far side of the body, the way the
	     shot went. The rest comes back at whoever fired. ]]
	FarShare = 0.7,

	SprayParticles = 17,
	SpraySpeed = 34,
	SpraySpread = 24, -- degrees around the way it goes
	SprayLifetime = 0.55,

	--[[ Few, thin and gone in half a second, and carried along with the spray: many
	     dark ones in one place were a black ball where the hit should have been. ]]
	MistParticles = 7,
	MistSpeed = 11,
	MistLifetime = 0.6,
	MistSize = 1.5,
	MistClear = 0.68,

	--[[
		The heavy layer: gouts.

		Spray is a fine mist of fast droplets and mist is the cloud it leaves —
		together they read as "a red puff", which is fine for a graze and wrong
		for a body coming apart. Gouts are the third answer: few, large, slow, and
		fully gravity-bound, so they arc out of the wound and fall. They are what
		makes a gib look like it had mass.

		Deliberately a small count. Six heavy droplets that visibly travel read as
		more violent than forty that do not, and they are the expensive ones — big
		particles that live a full second are the layer that costs fill rate.
	]]
	GoutParticles = 6,
	GoutSpeed = 20,
	GoutSpread = 38,
	GoutLifetime = 1.05,
	GoutSize = 0.42,

	--[[ The squib: a single bright pop on the frame of impact, gone in three.
	     It is the cheapest readability win in the whole system — the eye finds
	     the wound before it finds the blood, and without it a hit at distance
	     reads as a miss. ]]
	SquibParticles = 3,
	SquibLifetime = 0.07,
	SquibSize = 0.7,

	--[[ The second and third beats of a cut: seconds after it, and how much weaker each
	     is than the one before. A cut artery does not puff once and stop, and these
	     two are what the eye reads as a body still emptying. ]]
	SpurtDelays = { 0.22, 0.52 },
	SpurtFalloff = 0.55,
	-- Then it drips, for this long.
	DripSeconds = 4,

	--[[ What lands. A drop falls at Gravity, so where blood ends up is where it was
	     thrown and not a circle under the body; a splat is thrown at ThrowMin to
	     ThrowMax studs a second by its cause's Power. ]]
	Gravity = 85,
	ThrowMin = 24,
	ThrowMax = 52,

	DecalEnabled = true,
	DecalChanceOnHit = 0.55,
	DecalChanceOnKill = 1.0,
	--[[ How long a splat stays when nothing newer wants its place, a single drop, and
	     how long each takes to go: it dries away to nothing, it does not fade. ]]
	DecalLifetime = 90,
	DropLifetime = 60,
	GoTime = 5,

	--[[ Fresh blood is bright and wet, old blood nearly black and dull. A minute, in
	     steps: a mark is painted six times in its life and not once a frame. ]]
	DryTime = 60,
	DrySteps = 6,
	Wet = 0.16,
	Damp = 0.02,

	-- Pooling under a body that has stopped moving.
	PoolEnabled = true,
	PoolGrowTime = 2.6,
	PoolLifetime = 80,
	-- How much wider for each head, arm or leg that came off, and the most of it.
	PoolPerCut = 0.35,
	PoolMost = 5.4,
	-- And under a head or a limb of its own.
	PoolPiece = 2.1,

	--[[ How long a run takes to reach the bottom of its thread. ]]
	RunTime = 3,
})

--[[
	How long a body a player EARNED stays on the floor.

	A headshot is the point of this game — it is why the head multiplier is 4x and
	why the crosshair exists — and until now it produced exactly the same corpse as
	a burst into the shins, gone on the same clock. The body is the receipt, so a
	headshot leaves one that outlasts the fight it happened in.

	It has to BE there first. A gun's headshot leaves the body every time now, its
	head off (Scoring.BulletHeadshotsNeverGib); before that rule an AKM's up close,
	and a .357's from anywhere, burst it and had nothing for this to keep.

	A FLOOR, not a replacement. The Tank and the Metallic already lie there for
	60, and shortening those to make a headshot "special" would be the feature
	taking something away. It only ever raises: the Common's 35 becomes 55, the
	Tank's 60 stays 60.

	Protected from recycling too, and that is not a detail. MaxRagdolls is 48 and a
	horde fills it in seconds, so the FIFO is what actually decides how long a body
	lasts; a lifetime nothing defends is a number in a config file. Headshot bodies
	are the last to be recycled rather than never — see GoreService.ragdoll for why
	"never" would be worse.
]]
GoreConfig.Corpse = table.freeze({
	-- Above the Common's own 35 s, or the floor did nothing for 95% of kills.
	HeadshotLifetime = 55,

	--[[
		How much of the ragdoll ring headshot bodies may hold before they stop
		being passed over.

		Without a cap the feature eats the floor. Simulated against a sustained
		horde — a kill every 350ms into a 48-slot ring — an unlimited protection
		held headshot bodies for their full 35 seconds (this was 35 then) and
		dropped everything else to 1.7, so the room emptied of ordinary corpses to
		keep the earned ones. That is the gore system getting visibly thinner in
		exchange for a feature meant to make it richer.

		Past this share the recycling reverts to plain oldest-first — deliberately
		NOT to recycling protected bodies first, which was the obvious fix and is
		wrong: at a high headshot rate it INVERTED, holding the ordinary bodies
		while the earned ones cycled out fastest. Reverting to FIFO instead
		degrades smoothly to exactly the old behaviour, which is the correct floor.

		At half the ring, with GoreService's own ring run against that horde:

		  10% headshots   55s earned / 13s ordinary   (plain FIFO is 17s / 17s)
		  30% headshots   28s earned / 12s ordinary
		  50% headshots   18s earned / 16s ordinary
		  90% headshots   17s earned / 17s ordinary   — plain FIFO, as it should be

		Between hordes nothing is recycled and every headshot body lasts its 55.
	]]
	ProtectedShare = 0.5,
})

--[[ The one place that decides it, because two Debris timers watch every corpse
     — GoreService's and InfectedService's fallback — and the SHORTER one wins.
     Computed independently in both, a Common's 35-second body would have been
     destroyed by the fallback at 47 while the ragdoll record still believed it
     had 55, and the feature would have silently not worked on exactly the
     archetypes it was most visible on. ]]
function GoreConfig.corpseLifetime(base: number, region: string?): number
	if region == Enums.HitRegion.Head then
		return math.max(base, GoreConfig.Corpse.HeadshotLifetime)
	end
	return base
end

--[[ Screen-space feedback for the player who is being hit, not the one shooting.
     Kept restrained; a full-screen red wash every time a Common connects makes
     the game unreadable exactly when reading it matters most. ]]
GoreConfig.ScreenBlood = table.freeze({
	Enabled = true,
	DropletsPerHit = 3,
	MaxDroplets = 14,
	FadeTime = 4.0,
	BoomerBileFadeTime = 12.0,

	--[[
		Blood on the lens from a kill you made, not one made on you.

		This layer only ever fired when the PLAYER was hit, which left the most
		violent thing in the game — putting a shotgun through a Common's chest at
		contact range — entirely off the camera. Standing inside the spray and
		catching none of it is the one moment the gore system was not selling.

		Only for a body coming APART (gib or dismember), and only within
		SplashDistance. Every hit would be a permanently red screen, and a kill
		across the room is not something you would wear.

		SplashCooldown exists because a horde dies in clumps. Three bodies gibbed
		in the same tenth of a second is one event to the eye and should be one
		splash; without the gate it is three, and three lands as a wash that
		hides the next Common.
	]]
	SplashOnKill = true,
	SplashDistance = 9,
	SplashDroplets = 2,
	SplashCooldown = 0.35,
})

--[[ Hit-stop: the single cheapest trick in the satisfaction toolbox. Freezing
     everything for two frames on a kill makes the kill land physically. ]]
GoreConfig.HitStop = table.freeze({
	Enabled = true,
	NormalHitSeconds = 0.0,
	--[[
		A melee blow that CONNECTS, which is the one impact in the game that had no
		freeze at all.

		A gun's feedback is its recoil, its muzzle flash and its report — three
		things that fire whether or not the bullet found anything. A machete has
		none of that: the swing looks identical in an empty corridor and buried in
		a Common's chest, so without a freeze on contact there is nothing anywhere
		telling the player the difference. That is most of why melee reads as
		weightless next to shooting.

		Shorter than a kill freeze, because a machete swings two and a half times a
		second and a kill-length hold on each would be a slideshow. Only on a hit
		that does NOT kill — a lethal one already gets the bigger freeze through
		GoreService, and stacking them would double the longest one.
	]]
	-- Below KillSeconds, as the note says; at 0.045 a hit outweighed the kill.
	MeleeHitSeconds = 0.03,
	KillSeconds = 0.035,
	HeadshotKillSeconds = 0.06,
	GibSeconds = 0.09,
	BossHitSeconds = 0.02,
	TimeScale = 0.06, -- how far the world slows during the freeze
})

--[[
	The death clip, and the rule that keeps it from breaking anything.

	Enabled = true brings the owner's own clip back: a clean kill plays it first
	and only then falls. Off, every body falls from the hit that killed it.

	It is off because a clip falls one way whatever hit the body, and for its whole
	second nothing pushes the body at all. A clip and a ragdoll want the same
	Motor6Ds, so the clip has to go first and the fall has to wait. MaxHold is
	the longest it waits, so a clip that is long, mis-authored or reporting a
	nonsense length can never leave a body standing. A body that comes apart or
	burns never waited.
]]
GoreConfig.DeathAnimation = table.freeze({
	Enabled = false,
	MaxHold = 1.1,
})

--[[
	How a dead body falls.

	The shot pushes all of it alike, and Spot of that goes in where it landed, which
	turns the body round the place: hit in the shoulder it spins, in the chest it
	tips back. Of its own running speed it keeps only Keep. A Common sprints at 21
	and the starting gun pushes with 13, so with all of it kept a zombie shot in the
	chest ran on, dead, at whoever shot it.

	The joints are stiff for a moment and then slack. Stiff all the way down it
	falls like a board; slack from the start, like a sack.

	The numbers come from a rigid-body model, not from Roblox's own solver: the
	chest on the floor in 0.2 to 0.4 s, and most bodies within ten studs, all within
	fifteen. If bodies slide in Studio, raise Friction; if they turn over, lower Spot.
]]
GoreConfig.Fall = table.freeze({
	MaxSpeed = 30, -- studs a second, whatever the weapon claims
	Spot = 10,
	Lift = 0.22, -- upward, as a share of the push
	Keep = 0.35,
	JointFriction = 60, -- for a body as heavy as a Common; a heavier one gets more
	JointSlack = 12,
	SlackAfter = 0.2,
	Friction = 0.9,
	MaxSettle = 6, -- seconds; a body still rocking after them is stopped
	-- What pushes a body no weapon killed: the turret's rounds, a blast.
	Unarmed = table.freeze({ Bullet = 20, Explosive = 45 }),
})

--[[
	A burst: which of the neck, the shoulders and the hips let go, and how the
	pieces fly. Joints is how many, Out and Up are studs a second, each picked
	between its two numbers. The trunk goes at half of Out and a third of Up.

	Keyed by what did it (GoreService's cause), and Other is everything without a
	row. On the same model the pieces land about six studs off after a shotgun and
	ten after an explosion.
]]
GoreConfig.Tear = table.freeze({
	Shotgun = table.freeze({ Joints = { 3, 4 }, Out = { 14, 24 }, Up = { 24, 36 } }),
	Explosion = table.freeze({ Joints = { 5, 5 }, Out = { 18, 30 }, Up = { 34, 50 } }),
	Blunt = table.freeze({ Joints = { 1, 2 }, Out = { 12, 20 }, Up = { 16, 28 } }),
	Blade = table.freeze({ Joints = { 2, 3 }, Out = { 10, 16 }, Up = { 14, 24 } }),
	Other = table.freeze({ Joints = { 2, 4 }, Out = { 12, 20 }, Up = { 20, 32 } }),
	Spin = table.freeze({ 8, 16 }), -- radians a second
})

--[[
	How a body goes, when its time is up or the floor is full: behind everybody's
	back. When somebody is looking it waits, and then it sinks and fades on every
	screen (Attributes.Infected.Going) and the server takes it away Gone seconds after
	saying so, which has to be longer than the 1.2 a screen takes over it.

	Seen means nearer than Near, or in front of a player and nearer than the blood is
	drawn (Budget.CullDistance). Walls are not asked, so a body behind one may fade for
	nobody, which costs nothing.
]]
GoreConfig.Leaving = table.freeze({
	Gone = 1.5,
	Patience = 30, -- seconds a body whose time is up waits for backs to turn
	MaxFading = 8, -- at once; the next ones wait
	Spare = 24, -- bodies over MaxActiveRagdolls while they wait
	Near = 14,
	Facing = 0.34, -- the cosine of 70 degrees, past the corner of the widest view
	Reach = 4, -- studs a body sticks out round the spot that is asked about
})

--[[ Performance ceilings. Gore is the first thing to blow a frame budget, and a
     zombie game that stutters during a horde has failed at the one moment it
     needed to hold up. These caps are not optional. ]]
GoreConfig.Budget = table.freeze({
	MaxActiveGibs = 90,
	MaxActiveDecals = 160,
	--[[ Kept equal to GameConfig.Corpses.MaxRagdolls on purpose: GoreService
	     takes the TIGHTER of the two, so raising one and not the other is a
	     change that does nothing and looks like it worked. Both are 48 now,
	     which settled corpses being anchored is what pays for — see the note on
	     GameConfig.Corpses.MaxRagdolls for why that is affordable. ]]
	MaxActiveRagdolls = 48,
	--[[ Loose pieces the server is moving at once, over all bodies. A limp body is six
	     of them (eleven on an R15 rig), about what a horde on the end of an automatic
	     keeps in the air. A bomb in a crowd asks for hundreds: past this one limb
	     comes off each body and the rest of it falls in one piece. ]]
	MaxMovingPieces = 96,
	MaxGoreEventsPerSecond = 26, -- server-side throttle during a full horde
	CullDistance = 260, -- gore beyond this is never sent to a client
})

--[[
	The ceilings above are what a desktop can push. A phone cannot.

	A share of a full load, for whoever draws loose pieces of anything: the blood's
	particles below, and the pieces of a broken window (Effects/DebrisController).
	Console sits in between — fixed hardware, real GPU, but a shared memory budget
	and a player sitting three metres from the screen who will not miss the last
	few of anything.

	The event throttle and the cull distance are deliberately NOT scaled. Both are
	server-side decisions about what to SEND, and one client's hardware cannot be
	allowed to change what every other client receives.
]]
GoreConfig.BudgetScale = table.freeze({
	Desktop = 1.0,
	Console = 0.7,
	--[[ A tablet is not a phone. It has a real GPU and four times the screen, so
	     a phone's budget wastes it — but it is still a handheld with a shared
	     memory budget, so a desktop's does not fit either. It was folded into
	     Mobile until Device gained the class; before that, ANY class this table
	     did not recognise fell through `or 1.0` to the full desktop load, so
	     naming a new one without a row here would have been worse than not
	     naming it at all. ]]
	Tablet = 0.55,
	Mobile = 0.4,
})

--[[
	How much blood one screen holds at once, by device. Each number is a ring of slots
	made once at the start: nothing is built when somebody is shot, and past the last
	slot the mark nobody would miss is given up for the new one.

	Detail  how finely each is drawn: a splat is 4 parts on a phone, 7 on a tablet,
	        and 16 on a computer for the Fine ones, the nearest.
	Drops   single drops, and PerKill how many of them one kill throws.
	Runs    what runs down a wall from a splat. A phone has none.
	Cuts    cut ends, two for each limb that came off.
	Wounds  holes in bodies, of 5 parts on a computer, 3 on a tablet and 2 on a phone.
	Air     particles a second. A crowd that dies at once shares them out.

	With all of it on screen a tablet comes to 286 parts, a phone to 122 and a computer to
	a thousand. If an iPad 9 ever drops frames in a horde, halve its Splats first.
]]
export type Slots = {
	Detail: number,
	Fine: number,
	Splats: number,
	Runs: number,
	Pools: number,
	Drops: number,
	PerKill: number,
	Meat: number,
	Cuts: number,
	Wounds: number,
	Drips: number,
	Sprays: number,
	Air: number,
}

GoreConfig.Slots = table.freeze({
	Desktop = table.freeze({
		Detail = 3,
		Fine = 12,
		Splats = 24,
		Runs = 12,
		Pools = 12,
		Drops = 40,
		PerKill = 6,
		Meat = 24,
		Cuts = 40,
		Wounds = 30,
		Drips = 12,
		Sprays = 24,
		Air = 1400,
	}),
	Console = table.freeze({
		Detail = 2,
		Fine = 0,
		Splats = 17,
		Runs = 8,
		Pools = 8,
		Drops = 28,
		PerKill = 4,
		Meat = 17,
		Cuts = 28,
		Wounds = 17,
		Drips = 8,
		Sprays = 18,
		Air = 900,
	}),
	Tablet = table.freeze({
		Detail = 2,
		Fine = 0,
		Splats = 12,
		Runs = 4,
		Pools = 8,
		Drops = 16,
		PerKill = 3,
		Meat = 10,
		Cuts = 16,
		Wounds = 10,
		Drips = 6,
		Sprays = 16,
		Air = 700,
	}),
	Mobile = table.freeze({
		Detail = 1,
		Fine = 0,
		Splats = 8,
		Runs = 0,
		Pools = 6,
		Drops = 10,
		PerKill = 2,
		Meat = 6,
		Cuts = 10,
		Wounds = 10,
		Drips = 4,
		Sprays = 12,
		Air = 450,
	}),
}) :: { [string]: Slots }

--[[
	One device's share: its slots, and what its particle COUNTS are multiplied by.

	Every device gets all four layers of a burst, because dropping one changes what
	the effect reads as rather than only what it costs — a hit with no squib reads as
	a miss at distance, and one with no gouts reads as a graze. What scales is how many
	particles each layer emits, and softer than everything else here: they are gone in
	a second, and a two-droplet spray looks broken rather than cheap. Square-rooting
	the device scale halves the cut.

	A class nobody listed gets the phone's, so a new one can never cost more than it
	can carry.
]]
function GoreConfig.budgetFor(deviceClass: string): { slots: Slots, particles: number }
	local scale = GoreConfig.BudgetScale[deviceClass] or GoreConfig.BudgetScale.Mobile
	return {
		slots = GoreConfig.Slots[deviceClass] or GoreConfig.Slots.Mobile,
		particles = math.max(math.sqrt(scale), 0.45),
	}
end

return table.freeze(GoreConfig)
