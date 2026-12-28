--!strict
--[[
	WeaponConfig — every number that decides how a gun feels.

	Every weapon is tuned individually rather than dropped into an
	archetype. An AKM kicks harder than an AK-12, a Vector barely climbs at all,
	a PPSh-41 empties seventy-one rounds in four seconds and you feel every one
	of them. That per-gun identity is the whole reason to carry real models.

	Nothing about weapon behaviour is hard-coded anywhere else. Adding a weapon
	is: add a key to Enums.Weapon, add a block here, drop the model into
	ReplicatedStorage.Assets.Weapons. No new code.

	── MODEL NAMES ──────────────────────────────────────────────────────────────
	`modelName` is the literal name of the model in ReplicatedStorage.Assets.
	It is separate from the key because Roblox model names contain spaces, dots
	and parentheses that cannot be Luau identifiers — so the code says
	`AKS74U` and the artist keeps their file called "AKS-74U".

	── UNITS ────────────────────────────────────────────────────────────────────
	  damage        health removed by a torso hit at point-blank range
	  rpm           rounds per minute; fire delay is 60/rpm
	  spread        degrees of cone half-angle
	  recoil        degrees of camera kick
	  range         studs (roughly 28cm each at Roblox humanoid scale)
	  times         seconds

	── THE NUMBERS THAT MATTER ──────────────────────────────────────────────────
	A Common has 50 health, so `damage` reads directly as a shots-to-kill count,
	and that is how these are balanced:
	                      head   chest
	    marksman rifles   1      2 (the M24 1)
	    rifles and LMGs   2      3 or 4 (the M16A4 and the HK417 1 and 3)
	    SMGs              2 or 3 4 to 6
	    pistols           2 or 3 4 to 7 (the Magnum 1 and 2)
	    the shotguns      1 or 2 blasts within 15 studs
	An arm costs about twice what the chest does, and a leg a little less than that.
	A third of the horde is not plain: a Reinforced one has 100 and a Riot one 160.
	No hit kills by where it lands alone. The head is worth two and a half times the
	chest and the gun has to bring the rest, so where a magazine goes and which gun
	it is both count.

	── WHAT EACH CLASS IS FOR ───────────────────────────────────────────────────
	A gun is best at ONE thing, and the class says which. Inside a class guns are
	different, not better; a dearer one is worth 5 to 20 percent, or has a trick.
	    pistols     always there, never empty; half of what a rifle does
	    SMGs        light and quick within 80 studs; every round does little
	    rifles      good everywhere, best nowhere
	    LMGs        the most over a long fight (110 a second with the reload counted in);
	                slow to carry, blind from the hip, six seconds of nothing at the end
	    marksman    one to the head for a plain Common, and the same at 300 studs (the M1A EBR
	                and the M24 for a Reinforced one too); a missed shot costs, and at arm's
	                length they are slow
	    shotguns    one trigger pull, one or two bodies, within 20 studs; by 100 studs a
	                quarter of it is left, half with the Shotgun
	    melee       see THE MELEE LADDER
	With the reload counted in, an SMG does 70 to 85 a second to one body, a shotgun at
	arm's length 70 to 100, a rifle or a marksman rifle 90 to 100, and only the two LMGs do more
	(the M24 does 81, and is not for that).

	── GUNS OF ONE CARTRIDGE ────────────────────────────────────────────────────
	They hit about alike, and a longer barrel a little harder: 5.56 does 14 or 15 (21 from
	the long M16A4, which only fires as fast as a finger), 7.62 x 51 does 19 and 21 from
	an automatic. The marksman rifles stand above that on purpose, at 27 to 43, and the
	M24 far above it. A Reinforced one has 100, so a gun that is to drop one with a
	single hit to the head needs 40 whatever it is loaded with, and an automatic that did
	40 would be the only gun worth buying.

	docs/WEAPON_BALANCE.md has every gun's numbers side by side and how they were got.

	── HOW DAMAGE IS COMPUTED ───────────────────────────────────────────────────
	  final = damage
	          * regionMultiplier      (GameConfig.HitRegionMultipliers, head 2.5x;
	                                 BladeRegionMultipliers for a swing)
	          * falloffMultiplier     (lerped between falloffStart and falloffEnd)
	          * penetrationFalloff ^ (bodies already passed through)
]]

local Enums = require(script.Parent.Parent.Enums)
local NewGuns = require(script.Parent.Parent.Util.NewGuns)

export type FireMode = "Semi" | "Auto" | "Pump" | "Melee"
export type WeaponClass = "Pistol" | "SMG" | "Rifle" | "LMG" | "Marksman" | "Shotgun" | "Melee" | "Launcher"

--[[
	Pogo — Brickbattler's Pack's own movement tech, and the only reason the pack
	is not a re-upload of Roblox's classics.

	Shooting a surface throws you off it. The slingshot stomps straight down and
	goes straight up; the rocket shoves you away from wherever it landed, which
	is what makes shooting the wall behind you a move.

	── maxUpSpeed IS NOT OPTIONAL HERE ──────────────────────────────────────────
	The standalone pack leaves it off, and it is right to: a full twelve-stack
	chain throwing you most of a kilometre into the air IS brickbattle.

	This game cannot have that, and the reason is specific rather than squeamish.
	SpawnPlacement puts hordes ahead of the team using a flow window, and
	LevelService:getFlowDistance answers it by projecting a position onto a
	polyline. A survivor two hundred studs above the map projects somewhere
	meaningless, so the Director stops aiming at them and starts aiming at
	nothing — the horde does not arrive, and the round quietly stops working for
	everybody else on the server.

	So every profile here caps, and the cap is written in the units that decide
	it: with Roblox's gravity a launch of `v` reaches v²/2g studs, so 160 is
	about sixty-five studs of height. A survivor's own jump is 50, which is 7.2
	studs — SurvivorService.baseJumpPower — so a fully stacked slingshot pogo
	goes about nine times as high as jumping, and a rocket jump about six.

	A rooftop, in other words, and a good one. Not a way out of a level.
]]
export type PogoProfile = {
	power: number, -- the first launch of a chain
	stack: number, -- added per launch after the first
	maxStacks: number,
	window: number, -- a chain quieter than this starts again at one
	maxUpSpeed: number, -- the ceiling. See above; never 0 in this game.
	--[[ Away from what was hit, rather than straight up. The rocket's whole
	     character; the slingshot ignores it and stomps. ]]
	directional: boolean,
	--[[ How far BELOW the shooter the shot has to land. The slingshot demands a
	     downward hit because it is a stomp; the rocket asks for nothing. ]]
	minDrop: number,
	--[[ And how far away it may land. A launch off a wall on the far side of a
	     street is a grappling hook, not a pogo. ]]
	maxRange: number,
}

--[[
	Paint — the other half of what a paintball gun IS.

	The classic repaints whatever it hits and everyone remembers it for that, not
	for the five damage. This game's version shipped with the damage and none of
	the paint, which makes it an SMG with a silly name.

	── WHAT THE CLASSIC ACTUALLY DID ────────────────────────────────────────────
	    if hit:GetMass() < 1.2 * 200 then
	        hit.BrickColor = ball.BrickColor
	    end

	That mass test is the whole design and it is a better rule than it looks. A
	part's mass is its volume times its material density, so the limit is really
	a SIZE limit: props, crates, panels and railings repaint, and the floor,
	the sky-high warehouse wall and the street do not. A paintball gun that
	recolours an entire building reads as a bug even when it is working.

	── ONE COLOUR PER SHOT, NOT PER GUN ─────────────────────────────────────────
	The classic tool fires one colour, whichever the ball was built in. A palette
	sprayed at random is the deliberate change: it is instantly readable as a
	paintball gun from across a room, it makes two players painting the same
	corridor legible as two players, and it costs nothing. Said plainly because
	it IS a change, and the rest of this block is not.

	── AND A BUDGET, WHICH THE CLASSIC HAD NO NEED OF ───────────────────────────
	A brickbattle server has one paintball gun and a dozen bricks. This has a
	1000rpm version of it and a map with several thousand parts, and every
	repaint is a property change replicated to everybody. `budget` is the number
	of DISTINCT parts one round may recolour; painting over a part that is
	already painted is free and always allowed, so the cap bounds traffic without
	ever taking the gun away from the player holding it.
]]
export type PaintProfile = {
	--[[ Sprayed at random, one drawn per shot. More than a handful stops reading
	     as a palette and starts reading as noise. ]]
	colors: { Color3 },
	--[[ The classic's 1.2 * 200, kept exactly. See above for why a mass limit is
	     the right shape for a size rule. ]]
	maxMass: number,
	--[[ Distinct parts per round. Repaints of something already painted do not
	     count against it. ]]
	budget: number,
}

--[[
	Lunge — the classic sword's second attack, and the half this game's version
	arrived without.

	    if (Tick - LastAttack < 0.2) then Lunge() else Attack() end

	Three damage tiers in the original: 5 for a touch, 10 for a slash, 30 for a
	lunge you trigger by clicking again immediately. The in-game sword had one
	flat swing, which is the Machete with a shorter reach and a faster arm — a
	worse Machete, sold for Robux.

	── THE 0.2 SECOND WINDOW CANNOT SURVIVE THE TRIP ────────────────────────────
	A classic Tool is limited by `Tool.Enabled`, which the script controls
	directly, so a double-click 0.2s apart is a thing a player can physically do.
	Here the swing rate is the WEAPON's: 140rpm is one swing every 0.43 seconds
	and MeleeService refuses anything faster. A 0.2s window would be a window no
	input could ever land in.

	So the window is what "click again immediately" MEANS in a rate-limited
	game — swing again as soon as you are allowed, rather than pausing — and the
	numbers are chosen so neither boundary is anywhere near a decision the
	network could flip:

	    swing            t = 0.00     delta —          normal
	    swing            t = 0.43     delta 0.43       LUNGE   (window 0.9)
	    ...locked until  t = 1.63
	    swing            t = 1.63     delta 1.20       normal  (window 0.9)

	0.43 sits 0.47s inside the window and 1.20 sits 0.30s outside it. Both sides
	run this same function on their own clock — the client to predict the swing
	it is about to play, the server to decide what it is worth — and a
	disagreement would take jitter measured in hundreds of milliseconds.

	── AND IT IS NOT FREE DAMAGE ────────────────────────────────────────────────
	The cycle above is 960 damage in 1.63 seconds, against 560 a second swinging
	normally: within a few percent of the same, which is the point. What a lunge
	buys is BURST and REACH — one blow big enough to matter to a special, from
	further than the sword can otherwise touch — and what it costs is 1.2 seconds
	of standing still in a game where that is the expensive part. A sidegrade, as
	everything in this pack has to be.
]]
export type LungeProfile = {
	--[[ Seconds since the last swing inside which the next one lunges. Must sit
	     comfortably above the weapon's own fire delay, or no input can reach it,
	     and comfortably below `cooldown`, or a lunge chains into another. ]]
	window: number,
	--[[ How long after a lunge before anything may be swung. This is the whole
	     cost of the attack, and it is what forces the alternation above. ]]
	cooldown: number,
	damageMultiplier: number, -- the classic's 30 against its 10
	rangeMultiplier: number, -- a thrust reaches further than an arc
}

--[[
	A round that actually FLIES.

	Every other weapon in this game is hitscan: the ray is cast the frame the
	trigger goes down and the shot has already landed. That is right for bullets
	and it is right for the RPG-7, whose rocket is fast enough that a travelling
	one would be a rendering detail rather than a mechanic.

	This is for the one weapon where the travel IS the mechanic. A round with a
	speed can be led, can be dodged, can be shot past a corner, and arrives after
	a beat you can hear coming — none of which a hitscan launcher can offer, and
	all of which are why somebody would carry it over the RPG-7 rather than
	instead of it.

	── IT COSTS THE DIRECT HIT ─────────────────────────────────────────────────
	A hitscan blast weapon does its bullet damage AND its explosion — a rocket in
	a Tank's chest is a direct hit plus a blast, which is what makes a good shot
	better than a panicked one. A travelling round has no pellet to land, so it
	is the blast and nothing else. `damage` on a weapon with one of these is
	therefore dead, and the blast carries the whole weapon.

	── AND IT FLIES FLAT ───────────────────────────────────────────────────────
	`gravity = false` hangs a force on the round that cancels its own weight,
	which is the same trick the classic slingshot's pellet uses. A rocket that
	arced would be a grenade launcher, and aiming one at a Hunter on a roof would
	be guesswork rather than a shot.

	ProjectileService owns the flight, the contact test and the detonation. Its
	swept-ray contact is what makes a fast round reliable: `.Touched` misses fast
	movers, and a rocket that passes through a wall is worse than one that is
	slow.
]]
export type ProjectileProfile = {
	speed: number, -- studs per second
	--[[ Seconds before it gives up and goes off wherever it is. A backstop, not a
	     range: at any sane speed the round meets something first. Without it, a
	     shot fired at the sky is a live object forever. ]]
	lifetime: number,
	size: Vector3,
	color: Color3,
	--[[ Whether it falls. False cancels its weight; see above. ]]
	gravity: boolean,
	--[[ Tumble, in radians per second. Cosmetic, and worth having: a round with
	     no spin at all reads as a sliding prop rather than a thing in flight. ]]
	spin: number,
	--[[
		The model this round WEARS, by the name it has in Assets.Weapons.

		Absent, the round looks for `<weaponId>Round` — a convention that only
		finds anything if somebody happened to name a model that way, and which
		answers with nothing at all otherwise: you get the bare physics part, in
		`color`, which is where "it shoots a yellow brick" comes from.

		Naming it here is the fix and it is also the honest version: an author who
		built a model called "Walrus Ammo" should be able to say so rather than
		rename their asset to match a convention nothing told them about. Matched
		loosely, so spacing and case do not matter.
	]]
	model: string?,
	--[[ What flies is Wally, small (Assets/TinyWally). He leads with his head and rolls about the way he
	     goes, `spin` radians a second, where any other round tumbles. ]]
	wally: boolean?,
}

--[[
	A flame that stays where it lands.

	The LAMPLIGHTER tosses them one at a time, and each keeps burning: on the wall, the floor or the
	prop it met, or on the limb of whoever it met. The flare gun's flare is the same thing, brighter.
	Server/Combat/FlameService owns them from the moment they leave the gun, `projectile` says how one
	flies, and one without a `projectile` (the flare) begins to burn where the shot ended.
]]
export type FlameProfile = {
	kind: string, -- "lamp" or "flare": which fire the client puts on it
	weight: number?, -- of a part's own weight, while it flies: below 1 the arc is gentler
	burns: number, -- seconds, from where it lands. On a body it is as long as the body's own fire
	--[[ How near a zombie has to come to catch fire, in studs, and how many may before the flame is
	     used up. Neither: it lights the place and nobody. ]]
	reach: number?,
	catches: number?,
	-- How long a zombie burns that it has set alight, in seconds. Not said: until it falls, as from a molotov.
	lights: number?,
	most: number, -- burning at once, of one player's. The oldest goes out for a new one
}

export type WeaponDefinition = {
	id: string,
	displayName: string,
	modelName: string, -- name in ReplicatedStorage.Assets.Weapons / .Viewmodels
	--[[
		── THE WEAPON BRINGS ITS OWN BEHAVIOUR ──────────────────────────────────
		True for a weapon whose asset is a real Roblox Tool carrying its own
		scripts, and whose shooting, sounds and effects are ITS code rather than
		this game's.

		The four Brickbattle weapons are these. Their Tools ship complete —
		ServerLauncher, LocalLauncher, PogoServer, PogoClient, SwordScript, the
		Slingshot pair, the Explosion and Swoosh sounds, the fire and MouseLoc
		remotes — and the author's instruction is that those run, not a
		reimplementation of them.

		What it switches off here, because two systems doing one job is worse
		than either: no viewmodel, no carried world model (the Tool welds its own
		Handle the way Roblox does), and BallisticsService refuses a shot for it,
		since the Tool fires through its own remote.

		What it costs, written down rather than discovered: the game's ammo and
		reload HUD do not apply, and a kill made with one is credited through the
		Tool's own `creator` tag rather than through DamageService, so
		NativeToolService bridges that back or the kill counts for nobody.
	]]
	nativeTool: boolean?,
	slot: string,
	class: WeaponClass,
	fireMode: FireMode,

	damage: number,
	rpm: number,
	pellets: number, -- >1 turns the shot into a shotgun blast
	magSize: number,
	reserveMax: number, -- -1 means effectively infinite
	penetration: number, -- bodies one round passes through
	penetrationFalloff: number, -- damage retained per body pierced

	falloffStart: number,
	falloffEnd: number,
	falloffMin: number,
	maxRange: number,

	spreadHip: number,
	spreadAim: number,
	spreadMoving: number,
	spreadMax: number,
	bloomPerShot: number,
	bloomRecovery: number,

	recoilVertical: number,
	recoilHorizontal: number,
	recoilRecovery: number,
	kickback: number,

	reloadTime: number,
	reloadPerShell: number, -- >0 means shell-by-shell, interruptible by firing
	drawTime: number,
	aimTime: number,

	walkSpeedScale: number,
	aimWalkSpeedScale: number,
	aimFov: number,
	--[[ The gun has a scope on it, and this is the cross in it. Aimed, the player sees through it
	     (UI/ScopeView) and not over the gun. Only for one whose model shows a scope: with irons and a
	     small aimFov, as the MK11, one still looks along the gun. ]]
	scope: string?,
	--[[ What it shoots stays in a Tank or a Witch and goes no further, whatever it has left: a bolt with
	     feathers on it is no bullet. ]]
	boltStops: boolean?,
	--[[ Four that no gun has out of its box and only a part from the workbench brings (Config
	     /GunsmithConfig, Util/GunBuild), but for the Crossbow, which is quiet by itself. A sight one looks through, with a mark of its own: aimed, the
	     crosshair goes away for it. How much of a shot the horde hears. How far its flashlight reaches,
	     against everybody's. And a laser under the barrel. ]]
	optic: boolean?,
	quiet: number?,
	torch: number?,
	laser: boolean?,

	shakeMagnitude: number,
	shakeRoughness: number,
	tracerWidth: number,
	tracerColor: Color3,
	muzzleFlashSize: number,
	shellEject: boolean,

	gibPower: number,
	dismemberPower: number,
	knockback: number,

	--[[ Optional, and set together or not at all. A weapon with a blast radius
	     detonates where its shot lands, on top of whatever that shot already did
	     to the thing it hit — see BallisticsService. Absent on every weapon but
	     the RPG-7, and absent means "an ordinary gun", which is what all the
	     arithmetic above assumes. ]]
	blastRadius: number?,
	blastDamage: number?,
	--[[ What its blast takes from a rival in the middle, in EVERY MAN FOR THEMSELVES, where it is not
	     what every other blast takes there (EveryManConfig.Blast). ]]
	rivalBlast: number?,

	--[[ Whether the Director may put this on the floor. nil means yes, which is
	     every weapon but one — the default has to be "placeable" or adding a gun
	     would silently mean adding a gun nobody ever finds.

	     False is for a weapon whose PRICE is the design. See the RPG-7: it costs
	     ten won rounds, and a Director that hands one out free on a shelf has not
	     made it a bit cheaper, it has made the price meaningless. ]]
	placeable: boolean?,

	--[[ Unlocked by a Robux game pass rather than bought with Dollars, so it has
	     no EconomyConfig row and never will. A third way to own a weapon beside
	     buying one and finding one on the floor, and audit.py check 16 knows all
	     three — without this flag it correctly reports the weapon as unreachable.

	     It is not an ownership check. ProfileService decides that, by merging
	     PassService's grants into the set it publishes and sanitises against;
	     this only says where the weapon is SUPPOSED to come from. ]]
	passOnly: boolean?,

	--[[
		Owned only by redeeming a CODE. The fourth way to hold a weapon, beside
		buying one, finding one on a loot-room floor, and owning the pass.

		Not a flavour of passOnly, and the difference is where the record lives. A
		pass is Roblox's to remember and PassService asks for it every session; a
		code redemption has no authority to ask, so the profile writes it down —
		see ProfileService.codeWeapons, which is the only place this kind of
		ownership exists.

		It also cannot live in `owned` beside a bought weapon, which is the trap
		that makes this a flag rather than a one-liner: `owned` is filtered against
		EconomyConfig at load, so a weapon with no shop row would be silently
		dropped on every join. A code weapon HAS no shop row and never will.

		audit.py check 16 knows all four roads. Without this flag it correctly
		reports the weapon as unreachable — nothing sells it, no room drops it, no
		pass grants it.
	]]
	codeOnly: boolean?,

	--[[ Present only on the pack's two pogo weapons. Absent means an ordinary
	     gun that does not throw its user anywhere, which is all thirty-five of
	     the others. See PogoProfile above, and PogoService for what reads it. ]]
	pogo: PogoProfile?,
	--[[ Present only on the paintball gun. Absent means a gun that leaves the
	     scenery the colour it found it, which is every other weapon in the
	     roster. See PaintProfile above, and PaintService for what reads it. ]]
	paint: PaintProfile?,
	--[[ Present only on the classic sword. Absent means a melee weapon with one
	     attack, which is every other one in the roster. See LungeProfile above;
	     MeleeService reads it on the server and WeaponController predicts it on
	     the client, both through WeaponConfig.isLunge. ]]
	lunge: LungeProfile?,
	--[[ Present only on the Walrus Spec. Absent means a hitscan weapon, which is
	     every other one in the game including the other two launchers. See
	     ProjectileProfile above, and ProjectileService:launch for the flight. ]]
	projectile: ProjectileProfile?,
	-- What a shot of it leaves burning. See FlameProfile above.
	flame: FlameProfile?,
	--[[ How many looks its blast has, one after another: it goes off as a firework, and the client
	     draws that instead of the ordinary flash (the FireworkBurst remote). ]]
	firework: number?,
	--[[ Whether landing a shot sets the target on fire, through the same
	     InfectedService:ignite the molotov and the Incendiary requisition use.
	     Nil on every gun: bullets do not light people, and a flag that defaulted
	     the other way would be a design change disguised as a type. ]]
	ignites: boolean?,
	--[[
		Whether this is a PAIR — two guns, one in each hand.

		A declaration rather than something the asset pipeline works out. The
		geometry alone cannot decide it: a rifle whose scope was modelled as a
		child Model containing a part called Handle looks identical from the
		outside, and treating that as a dual-wield would break one gun to fix
		another. So the config says which weapons are pairs and the pipeline
		checks whether the art can actually be split; when it cannot, the pair
		falls back to one gun in one hand and says so in the log.

		The magazine is the PAIR'S, not one gun's — see the note on the dual
		pistols' magSize. Nothing else in the weapon table changes meaning.
	]]
	dualWield: boolean?,
	--[[
		A correction for a model that reads wrong, in DEGREES. It turns the gun's
		pictures (the hotbar's, the shop's and the loadout's), first person and
		every teammate's copy together, because they all take one answer from
		Shared/Util/ModelFacing and this is part of it.

		Most models say nothing about which way they point, so that answer is
		partly a guess, and a guess has three ways to be wrong: it can take the
		stock for the muzzle, the magazine for the top, or a model built backwards
		for one built right. The last is the dangerous one, because nothing gets
		changed and nothing in the log looks odd.

		The numbers say what the GUN should do in the hand: x first, which lifts
		the muzzle, then y, which swings it to the holder's left, then z, which
		rolls its right side up to the top. The ones that come up:
		    0, 0, 180    it was upside down
		    0, 180, 0    it pointed at whoever held it
		    180, 0, 0    both
		    0, 0, 90     its top was on its right side (-90: on its left)
		The lines it turns about are the hand's and do not go round with the gun,
		so a turn that needs two numbers is hard to work out in your head: once
		90, 0, 0 has the muzzle pointing at the sky, y only spins it there. Read
		one of those off instead. Set WEAPON at the top of
		studio-scripts/IconSheet.lua and run it: every quarter turn, each with its
		number under it.

		A blade that lies flat is stood on its edge by the game until there is a
		number here. Any number stops that, 0, 0, 0 included; the ones under
		IconSheet's pictures have that turn in them.

		The hand and the muzzle follow it. A gun turned round here is held at its
		real stock end and fires from its real front, for its owner and for
		everyone watching.

		A number belongs to the model it was read off. All of these come from the
		alpha61 and alpha63 probes, contact sheets and photos. Replace one of those
		models, or give it a Grip or a Muzzle attachment, and the guess underneath
		changes: run studio-scripts/GunFacingProbe.lua again, and most likely
		delete the line. A Grip in the model itself, front down the barrel and top
		up, is the better fix where you can make it. This is for when the model is
		somebody else's and you cannot.
	]]
	modelRotation: Vector3?,
	--[[
		How long the gun is in the WORLD, in studs from muzzle to butt: in a
		teammate's hands and lying on the floor. Left out, it is the size its
		model was built, which is right for a model made at Roblox's scale. This
		is for one that was not.

		First person needs none. It fits every gun to its own pose, which is why a
		model eighteen studs long can look right to whoever holds it while everybody
		they play with sees it go through that player's head.

		The tester's rifles are 3.5 to 7.5 studs long and the pistols 1.5 to 1.7,
		beside a survivor of a little over five. Like modelRotation it belongs to
		the model: swap that for one at the right scale and delete the line. Not
		read for a pair. Leave it off a Classic Tool: Roblox holds the Tool itself,
		so this would size only the copy on the floor.
	]]
	worldLength: number?,
	--[[
		A turn for this weapon's PICTURES and nothing else: the hotbar's
		(UI/ItemIcon), the shop's and the loadout's (UI/WeaponPreview). On top of
		modelRotation and written the same way. No hand, muzzle or tracer moves.

		It is for the Classic Tools. Roblox holds those itself, by the Tool's own
		Grip property, and nothing in that says how a picture of one should lie.
		Every other weapon is held by the same answer its picture is drawn by, so
		a picture that is wrong means the hands are wrong too, and the number
		belongs in modelRotation.

		It turns a Tool and nothing else. In a place without that Tool the picture
		is the game's own grey shape, which is already the right way round.

		To find one, set WEAPON at the top of studio-scripts/IconSheet.lua and
		run it: every quarter turn, each with its number under it.
	]]
	iconRotation: Vector3?,
	--[[
		The share of the hotbar tile's picture this weapon may fill, for that
		picture only: smaller stands further back. Left out, it is
		UITheme.ItemIcon.Fill.

		Only for a model that comes out CUT OFF at the picture's edge. The tile
		stands back far enough for the model's parts, and an old Classic model
		is one small Part wearing a mesh that can be drawn far bigger than it.
		No script can ask how big a mesh like that is, so this is judged by eye
		on studio-scripts/IconSheet.lua.
	]]
	iconFill: number?,
	--[[
		Whether this weapon is FOUND rather than bought.

		A floor-only weapon is deliberately absent from EconomyConfig.Catalogue —
		it cannot be purchased, cannot be put in a loadout, and exists in exactly
		one place in the world. InventoryService:pickup reads FL_Slot and
		FL_ItemId and never asks whether the player owns anything, so the pickup
		path works without a catalogue row; the LOADOUT path does not, which is
		the whole point.

		Declared rather than inferred, because "not in the catalogue" is far more
		often a mistake than an intention — audit.py fails every other weapon for
		it and honours this flag as the one way to say you meant it.
	]]
	floorOnly: boolean?,

	--[[
		── THE CAPACITOR BANK ───────────────────────────────────────────────────
		How long the first shot of a burst waits, and how long the charge survives
		once you stop.

		Present on exactly one weapon, and absent means "the trigger fires the
		gun", which is what every other weapon in the roster does.

		`spinUp` is the cold start: the trigger goes down, the charge cue plays,
		and the shot lands this many seconds later. `spinHold` is how long the
		charge stays up after a shot, so a player working an engagement pays the
		spool ONCE rather than on every trigger pull. Two seconds is a comfortable
		five shot-intervals at this weapon's rate — you can pace your shots and
		stay hot; you cannot walk away, come back and be hot.

		That split is the whole design. A flat per-shot delay would make the
		weapon feel broken; a flat one-off delay with no decay would make it free
		after the first shot of the round. This makes it a weapon you commit to an
		engagement with.

		── THE PRESS IS THE COMMITMENT ─────────────────────────────────────────
		Letting go mid-charge does not cancel it: the shot still lands, aimed
		wherever the player is looking when it does. That is not leniency, it is
		the only version that survives contact with a player's instincts — the
		instinct with a slow gun is to TAP it, and a charge that cancels on
		release fires nothing at all for somebody who taps.

		── AUTO ONLY ───────────────────────────────────────────────────────────
		The spool is driven by WeaponController's held-trigger loop, which only
		runs for `fireMode == "Auto"`. On a Semi or Pump weapon the trigger fires
		once per press and would return during the spool, so the gun would simply
		never shoot. Do not put these on one without teaching that loop first.
	]]
	spinUp: number?,
	spinHold: number?,
}

local WHITE_HOT = Color3.fromRGB(255, 236, 190)
local AMBER = Color3.fromRGB(255, 196, 92)
--[[ Deeper and redder than a tracer, because it is not one. See the
     Flamethrower: twelve fat short ones of these a shot is the flame. ]]
local FLAME = Color3.fromRGB(255, 122, 40)

--[[ Tesla Rifle: one thin long one of these a shot is the arc. Pale rather than
     saturated, because a blue tracer at full chroma reads as a sci-fi laser and
     this is supposed to look like something that hurts. ]]
local ARC = Color3.fromRGB(150, 214, 255)

local WeaponConfig = {}

--[[
	Every weapon in the game. Iterate this table, never the module itself — the
	module also carries helper functions and mixing the two is how you end up
	reading `.damage` off a function.
]]
--[[
	How far into a pump gun's fire cycle the pump itself happens.

	Not at the shot and not at the end — a beat after the blast is where the hand
	actually moves, and it is what makes a pump shotgun feel worked rather than
	waited on.

	Shared rather than owned by the client, because THREE things now key off this
	instant and they have to be the same instant: the shooter's viewmodel kick,
	the pump sound, and — since the shotgun got a clip of its own — the pump
	animation on the character, which is what everyone ELSE sees. Two copies of
	0.45 in two files is two copies until somebody tunes one of them, and then it
	is a teammate whose hands work the action after the sound.
]]
WeaponConfig.PumpPoint = 0.45
--[[ And how far into the end of a reload that goes shell by shell, in the player's own hands: by
     then the hand is back on it, and it is home again as the reload ends. (A shot breaks one off at
     any moment, this one too: Guns/Shells.) A model whose fore-end cannot be seen to move is only
     heard, and that at the end. ]]
WeaponConfig.RackPoint = 0.42

WeaponConfig.Definitions = {

	--[[ The sidearm everyone starts with. .45 ACP means four to the chest of a
	     Common where a 9mm takes five, and the eight-round magazine is what
	     stops that from being strictly better than a primary. ]]
	[Enums.Weapon.M1911A1] = {
		id = Enums.Weapon.M1911A1,
		displayName = "M1911A1",
		--[[ "M1911" rather than "M1911A1", because that is what the supplied model
		     is called. The loader tries modelName, then id, then displayName — the
		     last two are still M1911A1 — so a folder holding either name resolves,
		     and this one was grey-boxing a perfectly good model sitting in the
		     right place under a perfectly reasonable name. ]]
		modelName = "M1911",
		slot = Enums.Slot.Secondary,
		class = "Pistol",
		fireMode = "Semi",

		damage = 13,
		rpm = 400,
		pellets = 1,
		magSize = 8,
		reserveMax = -1,
		penetration = 1,
		penetrationFalloff = 0.5,

		falloffStart = 110,
		falloffEnd = 400,
		falloffMin = 0.55,
		maxRange = 900,

		spreadHip = 1.5,
		spreadAim = 0.3,
		spreadMoving = 0.9,
		spreadMax = 5.0,
		bloomPerShot = 0.6,
		bloomRecovery = 4.8,

		recoilVertical = 1.35,
		recoilHorizontal = 0.4,
		recoilRecovery = 9.0,
		kickback = 0.16,

		reloadTime = 1.7,
		reloadPerShell = 0,
		drawTime = 0.35,
		aimTime = 0.18,

		walkSpeedScale = 1.0,
		aimWalkSpeedScale = 0.72,
		aimFov = 62,

		shakeMagnitude = 0.65,
		shakeRoughness = 8,
		tracerWidth = 0.055,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.05,
		shellEject = true,

		gibPower = 0.08,
		dismemberPower = 0.3,
		knockback = 14,
	},

	--[[ Beretta's answer to the same question the M1911 asks, and the reason to
	     carry it is capacity rather than punch. Fifteen rounds against seven, at
	     rather less per round — the 1911 ends an argument, this one has a longer
	     argument. Free-adjacent on purpose: it is the first thing a new player can
	     buy, and it should teach that a cheap sidegrade is a real choice. ]]
	[Enums.Weapon.M9] = {
		id = Enums.Weapon.M9,
		displayName = "M9",
		modelName = "M9",
		slot = Enums.Slot.Secondary,
		class = "Pistol",
		fireMode = "Semi",

		damage = 10,
		rpm = 450,
		pellets = 1,
		magSize = 15,
		reserveMax = -1,
		penetration = 1,
		penetrationFalloff = 0.55,

		falloffStart = 60,
		falloffEnd = 220,
		falloffMin = 0.42,
		maxRange = 500,

		spreadHip = 1.7,
		spreadAim = 0.45,
		spreadMoving = 1.1,
		spreadMax = 5.5,
		bloomPerShot = 0.5,
		bloomRecovery = 6.0,

		recoilVertical = 0.9,
		recoilHorizontal = 0.32,
		recoilRecovery = 11.0,
		kickback = 0.11,

		reloadTime = 1.7,
		reloadPerShell = 0,
		drawTime = 0.3,
		aimTime = 0.16,

		walkSpeedScale = 1.0,
		aimWalkSpeedScale = 0.78,
		aimFov = 66,

		shakeMagnitude = 0.45,
		shakeRoughness = 9,
		tracerWidth = 0.05,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 0.95,
		shellEject = true,

		gibPower = 0.03,
		dismemberPower = 0.15,
		knockback = 7,
	},
	--[[ The step before the Magnum: seven rounds, an ordinary magazine, and most of the kick. One to the head
	     of a Common like the revolver, one more to the chest, and hardly anything left for whoever
	     stands behind. ]]
	[Enums.Weapon.DesertEagle] = {
		id = Enums.Weapon.DesertEagle,
		displayName = "Desert Eagle",
		modelName = "Desert Eagle",
		slot = Enums.Slot.Secondary,
		class = "Pistol",
		fireMode = "Semi",

		--[[ 22: one to the head of a plain Common (55), three to the chest where the Magnum takes two, five to
		     an arm. ]]
		damage = 22,
		rpm = 230,
		pellets = 1,
		magSize = 7,
		reserveMax = -1,
		penetration = 2,
		penetrationFalloff = 0.5,

		falloffStart = 150,
		falloffEnd = 460,
		falloffMin = 0.62,
		maxRange = 1000,

		spreadHip = 2.1,
		spreadAim = 0.26,
		spreadMoving = 1.1,
		spreadMax = 6.5,
		bloomPerShot = 1.5,
		bloomRecovery = 4.6,

		recoilVertical = 3.4,
		recoilHorizontal = 0.8,
		recoilRecovery = 6.5,
		kickback = 0.42,

		reloadTime = 2.1,
		reloadPerShell = 0,
		drawTime = 0.42,
		aimTime = 0.21,

		walkSpeedScale = 1,
		aimWalkSpeedScale = 0.7,
		aimFov = 60,

		shakeMagnitude = 1.6,
		shakeRoughness = 11,
		tracerWidth = 0.08,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.7,
		shellEject = true,

		gibPower = 0.25,
		dismemberPower = 0.6,
		knockback = 28,
	},

	--[[ Six rounds, and the only pistol that needs just one of them to the head.
	     The trade is a two-second reload and recoil that throws your aim off
	     the target entirely — you do not spray a Magnum, you place it. ]]
	[Enums.Weapon.Magnum357] = {
		id = Enums.Weapon.Magnum357,
		displayName = ".357 Magnum",
		modelName = ".357 Magnum",
		slot = Enums.Slot.Secondary,
		class = "Pistol",
		fireMode = "Semi",

		--[[ 30: one to the head of a plain Common (75), two to the chest, three to a leg (18 each).
		     No other pistol does it with one. ]]
		damage = 30,
		rpm = 200,
		pellets = 1,
		magSize = 6,
		reserveMax = -1,
		penetration = 2,
		penetrationFalloff = 0.65,

		falloffStart = 180,
		falloffEnd = 520,
		falloffMin = 0.7,
		maxRange = 1100,

		spreadHip = 2.4,
		spreadAim = 0.2,
		spreadMoving = 1.2,
		spreadMax = 7.0,
		bloomPerShot = 1.6,
		bloomRecovery = 5.0,

		recoilVertical = 4.0,
		recoilHorizontal = 0.9,
		recoilRecovery = 6.5,
		kickback = 0.48,

		reloadTime = 2.4,
		reloadPerShell = 0,
		drawTime = 0.45,
		aimTime = 0.22,

		walkSpeedScale = 1.0,
		aimWalkSpeedScale = 0.7,
		aimFov = 58,

		shakeMagnitude = 2.0,
		shakeRoughness = 11,
		tracerWidth = 0.09,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.8,
		shellEject = true,

		gibPower = 0.4,
		dismemberPower = 0.85,
		knockback = 38,
	},

	--[[
		The flare gun. A secondary that does almost no damage and is worth
		carrying anyway.

		Twelve on impact will not kill a Common — that is deliberate and it is
		the whole design. What it does is `ignites`, the same burn the molotov
		and the flamethrower own, so the shot is a fuse rather than a bullet:
		the body walks two more seconds and then goes down on fire, and the
		bodies behind it walk through what is left. Against a horde that is a
		slow answer and a bad one. Against a special coming down a corridor
		alone it is one shell.

		ONE SHELL, and a reload longer than a Magnum's. You break it, the spent
		case comes out, a new one goes in. Everything about the rhythm is meant
		to make the shot a decision — there is no second one for four seconds
		and nothing else in your hands until there is.

		AND IT LIGHTS THE ROOM. The flare burns where it lands. In a game called
		Fading Light, with a torch deliberately weaker than its own fog and a
		blackout event that kills every fixture in the map, this is the only
		thing a player carries that pushes the dark back — which is most of the
		reason to own one and none of the reason it is priced where it is.
	]]
	[Enums.Weapon.FlareGun] = {
		id = Enums.Weapon.FlareGun,
		displayName = "Flare Gun",
		modelName = "Flare Gun",
		-- Built 7.8 long and 5.5 high, as big as whoever held it. As the other pistols.
		worldLength = 1.6,
		slot = Enums.Slot.Secondary,
		class = "Pistol",
		fireMode = "Semi",

		damage = 12,
		rpm = 60,
		pellets = 1,
		magSize = 1,
		reserveMax = -1,
		-- A flare stops in the first thing it touches. It is a lit stick, not a
		-- bullet, and one that punched through two bodies would set neither.
		penetration = 0,
		penetrationFalloff = 1.0,

		--[[ No falloff worth the name. The impact damage is already negligible,
		     and the burn it starts does not care how far it travelled — so a
		     flare across a courtyard lights the thing it hits exactly as well as
		     one at arm's length. That is the one generous thing about it. ]]
		falloffStart = 300,
		falloffEnd = 900,
		falloffMin = 0.85,
		maxRange = 900,

		spreadHip = 2.0,
		spreadAim = 0.4,
		spreadMoving = 1.4,
		spreadMax = 5.0,
		bloomPerShot = 0,
		bloomRecovery = 5.0,

		recoilVertical = 2.2,
		recoilHorizontal = 0.5,
		recoilRecovery = 7.0,
		kickback = 0.22,

		--[[ Four seconds, break-action, one shell at a time. reloadPerShell is
		     what makes the hand carry a round to the breech rather than slap a
		     magazine in — see AmmoConfig.Magazines.FlareShell, which is the LIVE
		     shell, as against the spent case in Casings. ]]
		--[[ reloadPerShell is the shell; reloadTime, on a per-shell weapon, is
		     the TAIL after the last one (the breech snapping shut). It was 4.0
		     as well, which made the reload eight seconds and ended it on a
		     pump rack. ]]
		reloadTime = 0.4,
		reloadPerShell = 3.6,
		drawTime = 0.4,
		aimTime = 0.2,

		walkSpeedScale = 1.0,
		aimWalkSpeedScale = 0.75,
		aimFov = 62,

		shakeMagnitude = 1.2,
		shakeRoughness = 8,
		--[[ Fat, slow and hot. The one tracer in the game a player is supposed
		     to WATCH — it is how you know where the fire is about to start. ]]
		tracerWidth = 0.26,
		tracerColor = Color3.fromRGB(255, 138, 46),
		muzzleFlashSize = 2.2,
		shellEject = true,

		--[[ It sets things alight and it does not take them apart, exactly as
		     the flamethrower does not. A burned body stays a body. ]]
		gibPower = 0.0,
		dismemberPower = 0.0,
		knockback = 6,

		-- The whole weapon, in one field. See DamageService.
		ignites = true,

		--[[ And what is left of the shot goes on burning where it landed, and lights the place. It lights
		     nobody who walks by: what sets a zombie on fire is being hit with it. ]]
		flame = {
			kind = "flare",
			burns = 8,
			most = 3,
		},
	},

	--[[ Two magazines' worth without a reload, and it is the reason the pair
	     exists: the 1911 places shots and this one keeps firing. Nine millimetre
	     means five to the chest of a Common where the .45 takes four, so the
	     twenty rounds are not free — they are the same total damage spread over
	     more trigger pulls and more time upright. ]]
	--[[ The enum id stays DualBerettas and the model is a Glock and a P220, which
	     looks like an oversight and is not: the id is what a PROFILE stores. It is
	     in every save's `owned` set and in the loadouts pointing at it, so
	     renaming it would un-buy this gun for everybody who has one. What the
	     player reads is displayName; what the asset pipeline looks for is
	     modelName; the id is a database key and nothing else. ]]
	[Enums.Weapon.DualBerettas] = {
		id = Enums.Weapon.DualBerettas,
		displayName = "Dual Pistols",
		modelName = "Dual Pistol",
		slot = Enums.Slot.Secondary,
		class = "Pistol",
		fireMode = "Semi",
		--[[ Two guns, one in each hand. The model is two child models with a
		     Handle each; the pipeline splits them, the world model welds one to
		     each hand, and the viewmodel poses an arm on each and alternates the
		     muzzle. See PlaceholderFactory.adoptDualWeapon. ]]
		dualWield = true,

		damage = 10,
		--[[ As fast as two hands click. It was 620, which no finger reaches: the number promised
		     what the gun never did, and in EVERY MAN FOR THEMSELVES, where a gun's pace decides what
		     one hit does, it made the pair the weakest pistol there. ]]
		rpm = 480,
		pellets = 1,
		--[[ Twenty for the PAIR, ten each. It was fifteen, the same as one M9
		     holds, with a longer reload than the M9's: the dearer gun put down
		     fewer bodies than the cheaper one. Firing alternates hands, and the
		     reload racks both at once, which is what makes 2.2 seconds fair for
		     two magazines. Thirty would be the highest-capacity secondary in the
		     game by a wide margin and the .357 pointless. ]]
		magSize = 20,
		reserveMax = -1,
		penetration = 1,
		penetrationFalloff = 0.5,

		falloffStart = 90,
		falloffEnd = 340,
		falloffMin = 0.5,
		maxRange = 800,

		spreadHip = 2.1,
		spreadAim = 0.55,
		spreadMoving = 1.1,
		spreadMax = 6.0,
		bloomPerShot = 0.5,
		bloomRecovery = 5.6,

		recoilVertical = 0.9,
		recoilHorizontal = 0.55,
		recoilRecovery = 10.5,
		kickback = 0.12,

		reloadTime = 2.2,
		reloadPerShell = 0,
		drawTime = 0.35,
		aimTime = 0.2,

		walkSpeedScale = 1.0,
		aimWalkSpeedScale = 0.74,
		aimFov = 64,

		shakeMagnitude = 0.45,
		shakeRoughness = 8,
		tracerWidth = 0.05,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 0.95,
		shellEject = true,

		gibPower = 0.05,
		dismemberPower = 0.2,
		knockback = 10,
	},

	--[[ The panic button. Full auto out of a pistol frame, which means the
	     magazine is gone in under two seconds and the cone opens faster than you
	     can correct — it is not a weapon you aim, it is a weapon you use to buy
	     the two steps back that let you draw something else. ]]
	[Enums.Weapon.Glock18] = {
		id = Enums.Weapon.Glock18,
		displayName = "Glock 18",
		modelName = "Glock 18",
		slot = Enums.Slot.Secondary,
		class = "Pistol",
		fireMode = "Auto",

		damage = 8,
		rpm = 1100,
		pellets = 1,
		magSize = 18,
		reserveMax = -1,
		penetration = 1,
		penetrationFalloff = 0.5,

		falloffStart = 70,
		falloffEnd = 280,
		falloffMin = 0.45,
		maxRange = 700,

		spreadHip = 2.8,
		spreadAim = 0.9,
		spreadMoving = 1.4,
		spreadMax = 8.5,
		bloomPerShot = 0.85,
		bloomRecovery = 5.0,

		recoilVertical = 1.05,
		recoilHorizontal = 0.75,
		recoilRecovery = 9.5,
		kickback = 0.13,

		reloadTime = 1.9,
		reloadPerShell = 0,
		drawTime = 0.32,
		aimTime = 0.18,

		walkSpeedScale = 1.0,
		aimWalkSpeedScale = 0.76,
		aimFov = 66,

		shakeMagnitude = 0.5,
		shakeRoughness = 9,
		tracerWidth = 0.05,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.0,
		shellEject = true,

		gibPower = 0.04,
		dismemberPower = 0.18,
		knockback = 8,
	},

	--[[ Two barrels, both of them yours, and then two and a half seconds of
	     being unarmed. It is the only secondary that gibs, and the only one that
	     asks a real question — because the reload is longer than a Hunter needs
	     to cross a room, firing the second barrel is a decision rather than a
	     reflex. ]]
	[Enums.Weapon.SawnOff] = {
		id = Enums.Weapon.SawnOff,
		displayName = "Sawn-Off",
		modelName = "Sawn-Off",
		slot = Enums.Slot.Secondary,
		class = "Shotgun",
		fireMode = "Semi",

		damage = 12,
		rpm = 220,
		pellets = 8,
		magSize = 2,
		reserveMax = -1,
		penetration = 2,
		penetrationFalloff = 0.75,

		falloffStart = 22,
		falloffEnd = 95,
		falloffMin = 0.16,
		maxRange = 300,

		spreadHip = 7.5,
		spreadAim = 5.4,
		spreadMoving = 1.2,
		spreadMax = 11.0,
		bloomPerShot = 0.7,
		bloomRecovery = 4.0,

		recoilVertical = 3.4,
		recoilHorizontal = 0.9,
		recoilRecovery = 6.5,
		kickback = 0.4,

		reloadTime = 2.5,
		reloadPerShell = 0,
		drawTime = 0.42,
		aimTime = 0.26,

		walkSpeedScale = 1.0,
		aimWalkSpeedScale = 0.7,
		aimFov = 68,

		shakeMagnitude = 1.5,
		shakeRoughness = 11,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.5,
		-- It breaks open. The fired hulls stay in the barrels until it does, so no shot
		-- throws one out of the side the way a pump gun's does.
		shellEject = false,

		gibPower = 0.85,
		dismemberPower = 0.9,
		knockback = 46,
	},

	--[[
		The RPG-7. A secondary by slot and by nothing else.

		Everything about it is arranged so that taking it is a real cost rather
		than an upgrade. The other five secondaries exist to answer "the primary
		is dry and there are twenty of them"; this one cannot answer that at all —
		one rocket, four in total, four and a half seconds to reload, and a blast
		that will kill YOU at the range a Common gets to. Carry it and you have
		given up the fallback the slot is for, in exchange for the one thing no
		other weapon in the game does: deleting a Tank, or a whole horde, once.

		The direct hit is deliberately small. Sixty is less than what the Magnum does
		to a head, and that is the point — the damage is the explosion, so a rocket
		that lands at somebody's feet is worth the same as one that hits them in
		the chest, and there is no reward for sniping with it. See
		BallisticsService, which detonates at wherever the shot lands.

		Not a Marksman and not a Shotgun: "Launcher" is its own class so the shop's
		stat bars do not normalise a 400-damage blast against a rifle roster and
		flatten every other gun's damage bar into nothing. That is the exact bug
		the melee/gun split in ShopController was written to fix.
	]]
	--[[
		── THE RPG-7 WALRUS SPEC ────────────────────────────────────────────────
		A birthday present, and the only weapon in this game addressed to one
		person. It comes from a code restricted to a single UserId — see
		CodeConfig's DAVIS-13TH — so it can never appear in a shop, in the pass,
		or on a loot-room floor, and `codeOnly` is what says so to audit.py.

		── WHAT MAKES IT DIFFERENT FROM THE RPG-7 ───────────────────────────────
		The round FLIES. Every other weapon in this game is hitscan, the two other
		launchers included: the ray is cast the frame the trigger goes down and the
		shot has already landed. This one puts an object in the world at 210 studs
		a second and detonates it wherever it first touches something.

		That is the whole weapon, and it cuts both ways. It can be led, shot past a
		corner, or sent down a corridor ahead of a horde — and it can also be
		walked out of, arrives late, and rewards a Hunter for moving. Against a
		Tank standing still it is strictly better than the RPG-7; against anything
		quick it is a harder shot.

		── AND IT IS A GIFT, SO IT IS GENEROUS ──────────────────────────────────
		550 against the RPG-7's 400, over 32 studs against its 26, with six in
		reserve against its two. That is deliberately above the roster and it costs
		the game nothing, because exactly one account can ever hold it.

		Where it is NOT generous is the thing that would actually break a round:
		the blast still hurts the person who fired it, on the same rule every other
		explosive follows. A birthday gun that could be fired at your own feet with
		impunity is a birthday gun that solves every Tank by standing still.
	]]
	[Enums.Weapon.RPG7WalrusSpec] = {
		id = Enums.Weapon.RPG7WalrusSpec,
		displayName = "RPG-7 Walrus Spec",
		modelName = "RPG-7 Walrus Spec",
		slot = Enums.Slot.Secondary,
		class = "Launcher",
		fireMode = "Semi",
		codeOnly = true,
		--[[
			Turned end for end, because it came out of the hand pointing behind
			the player.

			This is the escape hatch working as designed rather than a patch over
			it. ModelFacing takes a model with no Muzzle attachment to point down
			its longest side, and a launcher tube is longest along the barrel in
			BOTH directions -- the measurement is exact about the axis and has to
			guess at the sign from where the biggest part is. This model lost the
			guess.

			The permanent fix is one Attachment called Muzzle at the business end,
			which makes the reading exact and lets this line be deleted. See
			docs/WEAPON_MODELS.md. Until then, half a turn about the gun's own up,
			in both hands and on the hotbar, so none of them can disagree about
			which way the rocket leaves.
		]]
		modelRotation = Vector3.new(0, 180, 0),
		--[[ Never left on a shelf, for the same reason the RPG-7 is not: a
		     Director that hands out a weapon one person redeemed has not made it
		     rarer, it has made the code meaningless. ]]
		placeable = false,

		--[[ The walrus itself. See ProjectileProfile for why a travelling round
		     needs every one of these and what each costs.

		     210 studs a second is quick enough to hit a Common crossing a street
		     and slow enough to see coming — about a third of a second to cross a
		     room, which is the beat the whole weapon is built on. ]]
		projectile = {
			speed = 210,
			--[[ Six seconds is over a kilometre at this speed, so nothing fired at
			     anything ever reaches it. It is there so a shot at the sky is not a
			     live object forever. ]]
			lifetime = 6,
			size = Vector3.new(1.4, 1.4, 1.9),
			--[[ Walrus brown, and deliberately not the RPG's warhead green: the
			     two are the same silhouette at distance and the colour is the only
			     thing that says which one is coming at you. ]]
			color = Color3.fromRGB(122, 86, 62),
			--[[ Its owner's words: "make sure it shoots out tiny wally's as its rockets." It
			     named a model "Walrus Ammo" before, and the place has none by that name
			     among its weapons, so the bare part above flew instead: a brown brick. ]]
			wally = true,
			-- Flat. A rocket that arced would be a grenade launcher.
			gravity = false,
			spin = 9,
		},

		--[[ Dead, and it has to be written anyway because the field is required.
		     A travelling round lands no pellet — there is no ray to carry a direct
		     hit — so the blast below is the entire weapon. See ProjectileProfile. ]]
		damage = 0,

		blastRadius = 32,
		blastDamage = 550,

		rpm = 40,
		pellets = 1,
		magSize = 1,
		--[[ Six, against the RPG-7's two. The reserve is where a gift can be
		     generous without changing how the weapon behaves on any single shot. ]]
		reserveMax = 6,
		penetration = 1,
		penetrationFalloff = 1.0,

		--[[ No falloff, like the RPG-7 and for the same reason: the explosion is
		     at the impact point either way, so a distance rule would be one the
		     player cannot see. ]]
		falloffStart = 900,
		falloffEnd = 900,
		falloffMin = 1.0,
		maxRange = 900,

		--[[ Tighter than the RPG-7's, because a travelling round already punishes
		     a bad shot by letting the target walk out of it. Punishing it twice —
		     once with spread and once with travel time — would make the weapon
		     feel broken rather than demanding. ]]
		spreadHip = 1.4,
		spreadAim = 0.2,
		spreadMoving = 1.4,
		spreadMax = 2.8,
		bloomPerShot = 0.0,
		bloomRecovery = 6.0,

		recoilVertical = 6.0,
		recoilHorizontal = 1.4,
		recoilRecovery = 4.5,
		kickback = 0.7,

		reloadTime = 4.0,
		reloadPerShell = 0,
		drawTime = 0.85,
		aimTime = 0.4,

		walkSpeedScale = 0.9,
		aimWalkSpeedScale = 0.58,
		aimFov = 60,

		shakeMagnitude = 2.8,
		shakeRoughness = 12,
		--[[ No tracer. There is a rocket in the air to look at, and a streak drawn
		     to where a hitscan shot WOULD have landed would race the round it is
		     supposed to be. ]]
		tracerWidth = 0,
		tracerColor = AMBER,
		muzzleFlashSize = 3.2,
		shellEject = false,

		--[[ Zero for the same reason the RPG-7's are: ExplosiveAlwaysGibs already
		     takes apart everything the blast kills, and these drive a direct hit
		     this weapon does not have. ]]
		gibPower = 0.0,
		dismemberPower = 0.0,
		knockback = 80,
	},

	[Enums.Weapon.RPG7] = {
		id = Enums.Weapon.RPG7,
		displayName = "RPG-7",
		modelName = "RPG-7",
		-- The two posts on the tube are its hand grips, and they stood up. They hang now.
		modelRotation = Vector3.new(0, 0, 180),
		--[[ Built 18.7 long, and it went through the head of whoever carried it. As
		     long as the longest rifles, the Scoped Mk-18 and the M24. The Walrus
		     Spec was built 5.3 and is left at that. ]]
		worldLength = 7,
		slot = Enums.Slot.Secondary,
		class = "Launcher",
		fireMode = "Semi",

		damage = 60,
		--[[ The blast, which is the weapon. Radius is under the pipe bomb's 34
		     and damage under its 480, because a pipe bomb has to be thrown, has to
		     be found, and gathers the crowd before it goes off — this arrives on
		     demand and hits whatever you were already looking at. ]]
		blastRadius = 26,
		blastDamage = 400,

		rpm = 40,
		pellets = 1,
		magSize = 1,
		--[[ Three spare, four in total, and the ONLY secondary that is not
		     infinite — every other one is reserveMax -1, because the sidearm is the
		     promise that you are never truly empty. This one is not that promise.

		     A weapon that deletes a Tank has to run out, or the Tank stops being
		     an event. Ammo crates do refill it, on the same rule as any primary
		     (InventoryService gives a share of reserveMax), so the scarcity is
		     four shots BETWEEN crates rather than four a life. ]]
		reserveMax = 3,
		penetration = 1,
		penetrationFalloff = 1.0,

		--[[ No falloff at all. A rocket does not lose energy on the way, and
		     falloff on a blast weapon would be a rule the player cannot see: the
		     explosion is at the impact point either way. ]]
		falloffStart = 900,
		falloffEnd = 900,
		falloffMin = 1.0,
		maxRange = 900,

		spreadHip = 2.2,
		spreadAim = 0.4,
		spreadMoving = 2.0,
		spreadMax = 4.0,
		bloomPerShot = 0.0,
		bloomRecovery = 6.0,

		recoilVertical = 6.5,
		recoilHorizontal = 1.6,
		recoilRecovery = 4.5,
		kickback = 0.7,

		reloadTime = 4.5,
		reloadPerShell = 0,
		drawTime = 0.85,
		aimTime = 0.4,

		--[[ Slower carrying it, slower still aiming it. It is a tube on a
		     shoulder and the movement should say so before the player has fired
		     it once. ]]
		walkSpeedScale = 0.88,
		aimWalkSpeedScale = 0.55,
		aimFov = 60,

		shakeMagnitude = 2.6,
		shakeRoughness = 12,
		tracerWidth = 0.14,
		tracerColor = AMBER,
		muzzleFlashSize = 3.0,
		--[[ No casing. Nothing about an RPG ejects anything, and AmmoFactory would
		     otherwise throw a rifle shell out of the side of it. ]]
		shellEject = false,

		--[[ Zero, and not because it is gentle. GoreConfig.ExplosiveAlwaysGibs
		     means a rocket already takes apart everything it kills, the body its
		     own round struck included (GoreService:evaluate), so there is nothing
		     left for a gib score or a severed limb to decide. ]]
		gibPower = 0.0,
		dismemberPower = 0.0,
		knockback = 70,

		--[[ The only weapon in the game the Director may not place.

		     ItemPlacer discovers its classes from this file — "a new class is
		     placeable the moment it is defined", says its header — so adding a
		     Launcher class handed the Secondary deck a second entry, and a deck
		     of {Pistol, Launcher} dealt without replacement puts an RPG on every
		     other secondary pad. Free, on a map, against a shop price of ten won
		     rounds. ]]
		placeable = false,
	},

	--[[ The gore weapon. Ten pellets at contact range does not just kill a Common,
	     it disassembles one. Falls off to almost nothing past a corridor's
	     length, which is exactly the trade it should make. Reloads shell by
	     shell, and firing mid-reload keeps whatever you already loaded — that
	     interruptibility is a real tactical decision under pressure. ]]
	[Enums.Weapon.Shotgun] = {
		id = Enums.Weapon.Shotgun,
		displayName = "Shotgun",
		modelName = "Shotgun",
		slot = Enums.Slot.Primary,
		class = "Shotgun",
		fireMode = "Pump",

		--[[ A blast is 100, which drops a plain body when half of it lands; a Reinforced one (100)
		     and a Riot one (160) take two. Up close that is hardly more than the Tactical Shotty
		     does: the tight cone and the long reach are what the other 800 Dollars buy. ]]
		damage = 10,
		rpm = 75,
		pellets = 10,
		magSize = 8,
		--[[ Eighty shells, still the most any shotgun carries. 128 was three times what a rifle can do
		     with what it carries, and shells are the bulkiest thing here. ]]
		reserveMax = 80,
		penetration = 2,
		penetrationFalloff = 0.55,

		falloffStart = 35,
		falloffEnd = 150,
		falloffMin = 0.18,
		maxRange = 260,

		spreadHip = 4.6,
		spreadAim = 3.4,
		spreadMoving = 0.8,
		spreadMax = 7.0,
		bloomPerShot = 0.6,
		bloomRecovery = 6.0,

		recoilVertical = 4.8,
		recoilHorizontal = 0.95,
		recoilRecovery = 6.5,
		kickback = 0.62,

		reloadTime = 0.7,
		reloadPerShell = 0.42,
		drawTime = 0.6,
		aimTime = 0.26,

		walkSpeedScale = 0.94,
		aimWalkSpeedScale = 0.66,
		aimFov = 66,

		shakeMagnitude = 2.5,
		shakeRoughness = 10,
		tracerWidth = 0.04,
		tracerColor = AMBER,
		muzzleFlashSize = 2.2,
		shellEject = true,

		gibPower = 1.0,
		dismemberPower = 1.0,
		knockback = 64,
	},

	--[[ The cheap pump gun: two shells fewer, a wider cone and a shorter reach than
	     the Shotgun it sits beside. Same rhythm, and in a corridor nearly the same
	     gun; in the open it is not. ]]
	[Enums.Weapon.TacticalShotty] = {
		id = Enums.Weapon.TacticalShotty,
		displayName = "Tactical Shotty",
		modelName = "Tactical Shotty",
		--[[ Built standing on its butt, barrel along Y, with its sights on what
		     ModelFacing takes for its side. Two turns were guessed at here before
		     anybody could see the model, and both were wrong. This one was read off
		     the tester's contact sheet and the probe. It is the way both hands
		     already held this gun; its hotbar picture was seen from above. ]]
		modelRotation = Vector3.new(0, 0, 90),
		slot = Enums.Slot.Primary,
		class = "Shotgun",
		fireMode = "Pump",

		--[[ Two more than the Shotgun's pellet and two pellets fewer: 96 a blast to its 100, at arm's
		     length. What a gun 800 Dollars dearer has over it is how far that goes. ]]
		damage = 12,
		rpm = 75,
		pellets = 8,
		magSize = 6,
		reserveMax = 60,
		penetration = 2,
		penetrationFalloff = 0.7,

		falloffStart = 26,
		falloffEnd = 110,
		falloffMin = 0.18,
		maxRange = 320,

		spreadHip = 6.2,
		spreadAim = 4.2,
		spreadMoving = 1.3,
		spreadMax = 10.0,
		bloomPerShot = 0.6,
		bloomRecovery = 4.2,

		recoilVertical = 3.9,
		recoilHorizontal = 0.85,
		recoilRecovery = 6.8,
		kickback = 0.36,

		reloadTime = 0.75,
		reloadPerShell = 0.42,
		drawTime = 0.55,
		aimTime = 0.28,

		walkSpeedScale = 0.94,
		aimWalkSpeedScale = 0.66,
		aimFov = 64,

		shakeMagnitude = 1.4,
		shakeRoughness = 11,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.5,
		shellEject = true,

		gibPower = 0.55,
		dismemberPower = 0.7,
		knockback = 40,
	},

	--[[ Semi-automatic, which changes what a shotgun IS here. The pump guns make
	     you decide between each shell; this one lets you empty eight into a
	     Charger and asks for nearly four seconds back afterwards. Less in a shell to
	     pay for it. The quickest shotgun to do 450 damage at arm's length.
	     What the pump guns keep is the single shell that drops a Reinforced one. ]]
	[Enums.Weapon.M1014] = {
		id = Enums.Weapon.M1014,
		displayName = "M1014",
		modelName = "M1014",
		slot = Enums.Slot.Primary,
		class = "Shotgun",
		fireMode = "Semi",

		damage = 9,
		rpm = 200,
		pellets = 8,
		magSize = 8,
		reserveMax = 64,
		penetration = 2,
		penetrationFalloff = 0.68,

		falloffStart = 24,
		falloffEnd = 105,
		falloffMin = 0.17,
		maxRange = 310,

		spreadHip = 5.8,
		spreadAim = 4.0,
		spreadMoving = 1.35,
		spreadMax = 10.5,
		bloomPerShot = 0.75,
		bloomRecovery = 4.0,

		recoilVertical = 2.9,
		recoilHorizontal = 0.8,
		recoilRecovery = 7.5,
		kickback = 0.3,

		reloadTime = 0.7,
		reloadPerShell = 0.38,
		drawTime = 0.55,
		aimTime = 0.28,

		walkSpeedScale = 0.94,
		aimWalkSpeedScale = 0.66,
		aimFov = 64,

		shakeMagnitude = 1.25,
		shakeRoughness = 11,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.45,
		shellEject = true,

		--[[ 0.55, the Tactical's, and it was 0.45. DamageService counts a blast
		     whole now, so all eight pellets in a chest at contact range reach the
		     gore roll, and at 0.45 that still scored 1.11 against the 1.15 a gib
		     needs: nineteen point-blank chest kills in twenty fell over in one
		     piece, which is the "close shotgun kills make no gibs" report. 0.5 is
		     the least that bursts a full chest blast at all, and only with the
		     overkill term maxed out; 0.55 bursts it with a little to spare. Gore
		     only: GoreService is the one reader of gibPower, so the damage and
		     the kill are untouched. ]]
		gibPower = 0.55,
		dismemberPower = 0.62,
		knockback = 34,
	},

	--[[ Twelve shells in a drum, and the only shotgun that reloads as one piece
	     rather than shell by shell. That is the trade in both directions: nothing
	     else in the game holds a horde off for twelve continuous shots, and
	     nothing else leaves you standing there for three whole seconds when it
	     runs out. Weakest pellets of the four and the slowest finger of the two that
	     need no pump, because twelve shells is already the strongest thing about it. ]]
	[Enums.Weapon.DAO12] = {
		id = Enums.Weapon.DAO12,
		displayName = "DAO-12",
		modelName = "DAO-12",
		slot = Enums.Slot.Primary,
		class = "Shotgun",
		fireMode = "Semi",

		damage = 7,
		--[[ Its trigger turns the drum as well, so it is the slow one of the two. At 240 it was the
		     quickest shotgun, the one with the most shells and the best thing against a Tank there
		     was, all at once, and nobody had a reason to buy a pump gun. ]]
		rpm = 165,
		pellets = 8,
		magSize = 12,
		reserveMax = 72,
		penetration = 2,
		penetrationFalloff = 0.65,

		falloffStart = 22,
		falloffEnd = 100,
		falloffMin = 0.15,
		maxRange = 300,

		spreadHip = 6.6,
		spreadAim = 4.8,
		spreadMoving = 1.5,
		spreadMax = 11.0,
		bloomPerShot = 0.8,
		bloomRecovery = 3.8,

		recoilVertical = 2.6,
		recoilHorizontal = 0.9,
		recoilRecovery = 7.2,
		kickback = 0.28,

		reloadTime = 3.0,
		reloadPerShell = 0,
		drawTime = 0.65,
		aimTime = 0.3,

		walkSpeedScale = 0.92,
		aimWalkSpeedScale = 0.64,
		aimFov = 64,

		shakeMagnitude = 1.2,
		shakeRoughness = 11,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.4,
		shellEject = true,

		--[[ 0.55, the Tactical's, and it was 0.40, for the reason given on the
		     M1014. A blast is 56 since every gun does less, six more than a Common
		     has, so a chest at contact range no longer scores the 1.15 a gib needs:
		     that one stays whole. Gore only. ]]
		gibPower = 0.55,
		dismemberPower = 0.55,
		knockback = 30,
	},

	--[[ Seventy-one rounds at a thousand a minute. It empties in four seconds
	     and it is glorious. No bullet in the game does less than one of these; the
	     answer to being surrounded is simply to hold the trigger down. ]]
	[Enums.Weapon.PPSh41] = {
		id = Enums.Weapon.PPSh41,
		displayName = "PPSh-41",
		modelName = "(71 Mag) PPSh-41",
		slot = Enums.Slot.Primary,
		class = "SMG",
		fireMode = "Auto",

		damage = 9,
		rpm = 1000,
		pellets = 1,
		magSize = 71,
		reserveMax = 426,
		penetration = 1,
		penetrationFalloff = 0.5,

		falloffStart = 80,
		falloffEnd = 300,
		falloffMin = 0.42,
		maxRange = 650,

		spreadHip = 2.4,
		spreadAim = 1.0,
		spreadMoving = 1.5,
		spreadMax = 8.5,
		bloomPerShot = 0.32,
		bloomRecovery = 7.5,

		recoilVertical = 0.55,
		recoilHorizontal = 0.5,
		recoilRecovery = 13.0,
		kickback = 0.09,

		--[[ A 71-round drum is not a stick magazine. At 2.6 the cheapest of these did more than the three
		     that cost more; now holding the trigger is what it is best at, and this is the bill. ]]
		reloadTime = 3.4,
		reloadPerShell = 0,
		drawTime = 0.5,
		aimTime = 0.22,

		walkSpeedScale = 0.97,
		aimWalkSpeedScale = 0.7,
		aimFov = 64,

		shakeMagnitude = 0.4,
		shakeRoughness = 14,
		tracerWidth = 0.05,
		tracerColor = AMBER,
		muzzleFlashSize = 0.95,
		shellEject = true,

		gibPower = 0.04,
		dismemberPower = 0.18,
		knockback = 8,
	},

	--[[ The Vector's real party trick is that its action drives the recoil
	     downward, so it barely climbs. Fastest cyclic rate in the game and the
	     easiest to hold on a target — paid for with a thirty-round magazine
	     that lasts about a second and a half. ]]
	[Enums.Weapon.KrissVector] = {
		id = Enums.Weapon.KrissVector,
		displayName = "Kriss Vector .45",
		modelName = "Kriss Vector .45",
		slot = Enums.Slot.Primary,
		class = "SMG",
		fireMode = "Auto",

		damage = 10,
		rpm = 1100,
		pellets = 1,
		magSize = 30,
		reserveMax = 390,
		penetration = 1,
		penetrationFalloff = 0.5,

		falloffStart = 75,
		falloffEnd = 280,
		falloffMin = 0.42,
		maxRange = 620,

		spreadHip = 2.0,
		spreadAim = 0.7,
		spreadMoving = 1.3,
		spreadMax = 6.5,
		bloomPerShot = 0.3,
		bloomRecovery = 8.0,

		recoilVertical = 0.34,
		recoilHorizontal = 0.44,
		recoilRecovery = 15.0,
		kickback = 0.07,

		reloadTime = 2.1,
		reloadPerShell = 0,
		drawTime = 0.42,
		aimTime = 0.18,

		walkSpeedScale = 0.99,
		aimWalkSpeedScale = 0.72,
		aimFov = 64,

		shakeMagnitude = 0.35,
		shakeRoughness = 15,
		tracerWidth = 0.05,
		tracerColor = AMBER,
		muzzleFlashSize = 0.85,
		shellEject = true,

		gibPower = 0.05,
		dismemberPower = 0.2,
		knockback = 9,
	},

	--[[ Tiny, fast and extremely controllable. As little damage per round as
	     anything here, which makes it the weapon you pick when you would
	     rather never miss than ever hit hard. ]]
	[Enums.Weapon.MP7A1] = {
		id = Enums.Weapon.MP7A1,
		displayName = "MP7A1",
		modelName = "MP7A1",
		-- Upside down and pointing at whoever held it.
		modelRotation = Vector3.new(180, 0, 0),
		slot = Enums.Slot.Primary,
		class = "SMG",
		fireMode = "Auto",

		damage = 9,
		rpm = 950,
		pellets = 1,
		magSize = 40,
		reserveMax = 480,
		penetration = 1,
		penetrationFalloff = 0.5,

		falloffStart = 70,
		falloffEnd = 260,
		falloffMin = 0.4,
		maxRange = 600,

		spreadHip = 1.9,
		spreadAim = 0.65,
		spreadMoving = 1.2,
		spreadMax = 6.0,
		bloomPerShot = 0.28,
		bloomRecovery = 8.5,

		recoilVertical = 0.42,
		recoilHorizontal = 0.34,
		recoilRecovery = 14.0,
		kickback = 0.07,

		reloadTime = 2.0,
		reloadPerShell = 0,
		drawTime = 0.4,
		aimTime = 0.16,

		walkSpeedScale = 1.0,
		aimWalkSpeedScale = 0.74,
		aimFov = 64,

		shakeMagnitude = 0.3,
		shakeRoughness = 15,
		tracerWidth = 0.045,
		tracerColor = AMBER,
		muzzleFlashSize = 0.8,
		shellEject = true,

		gibPower = 0.03,
		dismemberPower = 0.16,
		knockback = 7,
	},

	--[[ The SMG for people who want a rifle. Slow for its class, heavy per
	     round, and the .45 hits hard enough that four to the chest drop a Common.
	     Kicks noticeably more than its siblings. It is the gun everybody starts
	     with, so that is the first thing the game teaches: four there or two to
	     the head, and the next one. ]]
	[Enums.Weapon.UMP45] = {
		id = Enums.Weapon.UMP45,
		displayName = "UMP-45",
		modelName = "UMP-45",
		slot = Enums.Slot.Primary,
		class = "SMG",
		fireMode = "Auto",

		--[[ 13, not 12, and that one point is four to the chest of a Common where it would be five.
		     Only as far as where it starts to fall off. ]]
		damage = 13,
		rpm = 600,
		pellets = 1,
		magSize = 25,
		reserveMax = 325,
		penetration = 1,
		penetrationFalloff = 0.55,

		falloffStart = 95,
		falloffEnd = 330,
		falloffMin = 0.5,
		maxRange = 700,

		spreadHip = 2.2,
		spreadAim = 0.75,
		spreadMoving = 1.4,
		spreadMax = 7.0,
		bloomPerShot = 0.45,
		bloomRecovery = 6.5,

		recoilVertical = 0.95,
		recoilHorizontal = 0.45,
		recoilRecovery = 10.0,
		kickback = 0.15,

		reloadTime = 2.3,
		reloadPerShell = 0,
		drawTime = 0.48,
		aimTime = 0.2,

		walkSpeedScale = 0.97,
		aimWalkSpeedScale = 0.7,
		aimFov = 63,

		shakeMagnitude = 0.7,
		shakeRoughness = 12,
		tracerWidth = 0.055,
		tracerColor = AMBER,
		muzzleFlashSize = 1.1,
		shellEject = true,

		gibPower = 0.09,
		dismemberPower = 0.3,
		knockback = 13,
	},

	--[[ The cheapest gun with a stock on it, and what a new player saves up for after a better pistol. It
	     empties itself before one has let go, climbs, and is done at the end of a room. In a doorway
	     nothing at this price does as much. (This one and the P90, the Desert Eagle, the Lever-Action
	     and the Crossbow are only there once their file is: Util/NewGuns.) ]]
	[Enums.Weapon.MAC10] = {
		id = Enums.Weapon.MAC10,
		displayName = "MAC-10",
		modelName = "MAC-10",
		slot = Enums.Slot.Primary,
		class = "SMG",
		fireMode = "Auto",

		--[[ 9 at 1100: a Common is down in a quarter of a second at arm's length, and three to the head do it.
		     Thirty rounds are gone in 1.6 seconds, half of them past whatever stands twenty steps away. ]]
		damage = 9,
		rpm = 1100,
		pellets = 1,
		magSize = 30,
		reserveMax = 360,
		penetration = 1,
		penetrationFalloff = 0.5,

		falloffStart = 45,
		falloffEnd = 190,
		falloffMin = 0.32,
		maxRange = 450,

		spreadHip = 3.2,
		spreadAim = 1.7,
		spreadMoving = 1.2,
		spreadMax = 10,
		bloomPerShot = 0.5,
		bloomRecovery = 7,

		recoilVertical = 0.6,
		recoilHorizontal = 0.75,
		recoilRecovery = 12,
		kickback = 0.11,

		reloadTime = 2,
		reloadPerShell = 0,
		drawTime = 0.36,
		aimTime = 0.16,

		walkSpeedScale = 1,
		aimWalkSpeedScale = 0.76,
		aimFov = 66,

		shakeMagnitude = 0.45,
		shakeRoughness = 16,
		tracerWidth = 0.05,
		tracerColor = AMBER,
		muzzleFlashSize = 1.15,
		shellEject = true,

		gibPower = 0.04,
		dismemberPower = 0.18,
		knockback = 8,
	},

	--[[ The other end of the same class, and its dearest. What is paid for is fifty rounds that go where
	     they are meant to; what it costs besides is the reload, which is as long as a drum's. ]]
	[Enums.Weapon.P90] = {
		id = Enums.Weapon.P90,
		displayName = "P90",
		modelName = "P90",
		slot = Enums.Slot.Primary,
		class = "SMG",
		fireMode = "Auto",

		--[[ Not the most a second of the submachine guns, and the one that puts the most of it where it
		     is looked at: next to no climb, the narrowest cone, the longest reach of them. ]]
		damage = 10,
		rpm = 900,
		pellets = 1,
		magSize = 50,
		reserveMax = 400,
		penetration = 1,
		penetrationFalloff = 0.6,

		falloffStart = 100,
		falloffEnd = 340,
		falloffMin = 0.5,
		maxRange = 720,

		spreadHip = 1.8,
		spreadAim = 0.55,
		spreadMoving = 1.1,
		spreadMax = 5.5,
		bloomPerShot = 0.24,
		bloomRecovery = 8,

		recoilVertical = 0.32,
		recoilHorizontal = 0.22,
		recoilRecovery = 14,
		kickback = 0.07,

		reloadTime = 3,
		reloadPerShell = 0,
		drawTime = 0.44,
		aimTime = 0.19,

		walkSpeedScale = 0.98,
		aimWalkSpeedScale = 0.74,
		aimFov = 60,

		shakeMagnitude = 0.35,
		shakeRoughness = 14,
		tracerWidth = 0.05,
		tracerColor = AMBER,
		muzzleFlashSize = 0.8,
		shellEject = true,

		gibPower = 0.05,
		dismemberPower = 0.2,
		knockback = 9,
	},

	--[[ A rifle cut down until it stopped behaving like one. Loud, blasty,
	     wildly inaccurate past twenty metres, and completely at home in a
	     stairwell. Sits between the SMGs and the rifles on purpose. ]]
	[Enums.Weapon.AKS74U] = {
		id = Enums.Weapon.AKS74U,
		displayName = "AKS-74U",
		modelName = "AKS-74U",
		slot = Enums.Slot.Primary,
		class = "SMG",
		fireMode = "Auto",

		--[[ Between the free UMP-45 and the other rifle with its barrel cut down, the Mk 18. Four to
		     the chest of a Common, as the UMP-45, and that holds a little further out. What it is
		     bought for is the rate. ]]
		damage = 13,
		rpm = 700,
		pellets = 1,
		magSize = 30,
		reserveMax = 330,
		penetration = 1,
		penetrationFalloff = 0.55,

		falloffStart = 85,
		falloffEnd = 290,
		falloffMin = 0.45,
		maxRange = 700,

		spreadHip = 3.0,
		spreadAim = 0.95,
		spreadMoving = 1.8,
		spreadMax = 8.0,
		bloomPerShot = 0.6,
		bloomRecovery = 6.0,

		recoilVertical = 1.25,
		recoilHorizontal = 0.6,
		recoilRecovery = 9.0,
		kickback = 0.2,

		reloadTime = 2.4,
		reloadPerShell = 0,
		drawTime = 0.5,
		aimTime = 0.22,

		walkSpeedScale = 0.96,
		aimWalkSpeedScale = 0.68,
		aimFov = 62,

		shakeMagnitude = 0.95,
		shakeRoughness = 12,
		tracerWidth = 0.06,
		tracerColor = AMBER,
		muzzleFlashSize = 1.6,
		shellEject = true,

		gibPower = 0.1,
		dismemberPower = 0.35,
		knockback = 15,
	},

	--[[ The reference weapon. Nothing about it is best in class, which is the
	     point — it is the gun you can hold for a whole round without ever
	     regretting it, and every other rifle here is described by how it
	     differs from this one. ]]
	[Enums.Weapon.M4A1] = {
		id = Enums.Weapon.M4A1,
		displayName = "M4A1",
		modelName = "M4A1",
		-- Upside down: the magazine was taken for its top.
		modelRotation = Vector3.new(0, 0, 180),
		slot = Enums.Slot.Primary,
		class = "Rifle",
		fireMode = "Auto",

		damage = 15,
		rpm = 750,
		pellets = 1,
		magSize = 30,
		reserveMax = 330,
		penetration = 2,
		penetrationFalloff = 0.6,

		falloffStart = 200,
		falloffEnd = 600,
		falloffMin = 0.62,
		maxRange = 1200,

		spreadHip = 2.5,
		spreadAim = 0.4,
		spreadMoving = 1.5,
		spreadMax = 6.5,
		bloomPerShot = 0.4,
		bloomRecovery = 6.5,

		recoilVertical = 0.95,
		recoilHorizontal = 0.38,
		recoilRecovery = 10.5,
		kickback = 0.17,

		reloadTime = 2.5,
		reloadPerShell = 0,
		drawTime = 0.5,
		aimTime = 0.22,

		walkSpeedScale = 0.96,
		aimWalkSpeedScale = 0.68,
		aimFov = 60,

		shakeMagnitude = 0.85,
		shakeRoughness = 12,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.25,
		shellEject = true,

		gibPower = 0.12,
		dismemberPower = 0.45,
		knockback = 17,
	},

	--[[ The M4 with the corners sharpened: a hundred more rounds a minute and
	     a little more climb to pay for it. Rewards short controlled bursts
	     over holding the trigger. ]]
	[Enums.Weapon.HK416A5] = {
		id = Enums.Weapon.HK416A5,
		displayName = "HK416A5",
		modelName = "HK416A5",
		-- Upside down: the magazine was taken for its top.
		modelRotation = Vector3.new(0, 0, 180),
		slot = Enums.Slot.Primary,
		class = "Rifle",
		fireMode = "Auto",

		damage = 14,
		rpm = 850,
		pellets = 1,
		magSize = 30,
		reserveMax = 330,
		penetration = 2,
		penetrationFalloff = 0.6,

		falloffStart = 195,
		falloffEnd = 580,
		falloffMin = 0.62,
		maxRange = 1150,

		spreadHip = 2.5,
		spreadAim = 0.4,
		spreadMoving = 1.5,
		spreadMax = 6.8,
		bloomPerShot = 0.42,
		bloomRecovery = 6.8,

		recoilVertical = 1.05,
		recoilHorizontal = 0.42,
		recoilRecovery = 10.0,
		kickback = 0.18,

		reloadTime = 2.4,
		reloadPerShell = 0,
		drawTime = 0.48,
		aimTime = 0.21,

		walkSpeedScale = 0.96,
		aimWalkSpeedScale = 0.68,
		aimFov = 60,

		shakeMagnitude = 0.85,
		shakeRoughness = 13,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.25,
		shellEject = true,

		gibPower = 0.12,
		dismemberPower = 0.45,
		knockback = 17,
	},

	--[[ Ten inches of barrel. Handles like an SMG, hits like a rifle, and
	     gives all of it back at range — the falloff starts less than half as
	     far out as the M4's. Best rifle in the building, worst in the street. ]]
	[Enums.Weapon.Mk18CQBR] = {
		id = Enums.Weapon.Mk18CQBR,
		displayName = "Mk 18 CQBR",
		modelName = "Mk 18 CQBR",
		-- Upside down: the magazine was taken for its top.
		modelRotation = Vector3.new(0, 0, 180),
		slot = Enums.Slot.Primary,
		class = "Rifle",
		fireMode = "Auto",

		damage = 15,
		rpm = 800,
		pellets = 1,
		magSize = 30,
		reserveMax = 330,
		penetration = 2,
		penetrationFalloff = 0.6,

		falloffStart = 95,
		falloffEnd = 340,
		falloffMin = 0.5,
		maxRange = 800,

		spreadHip = 2.1,
		spreadAim = 0.45,
		spreadMoving = 1.25,
		spreadMax = 6.5,
		bloomPerShot = 0.4,
		bloomRecovery = 7.5,

		recoilVertical = 1.15,
		recoilHorizontal = 0.45,
		recoilRecovery = 11.0,
		kickback = 0.2,

		reloadTime = 2.35,
		reloadPerShell = 0,
		drawTime = 0.42,
		aimTime = 0.19,

		walkSpeedScale = 0.98,
		aimWalkSpeedScale = 0.71,
		aimFov = 61,

		shakeMagnitude = 1.0,
		shakeRoughness = 13,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.5,
		shellEject = true,

		gibPower = 0.13,
		dismemberPower = 0.45,
		knockback = 18,
	},

	--[[ Modernised, and it shows: the AKM's punch with most of the climb
	     engineered out. A little slower than the M4 and hits harder for it. The
	     dearest rifle, and by a little the best one if you can only have one. ]]
	[Enums.Weapon.AK12] = {
		id = Enums.Weapon.AK12,
		displayName = "AK-12",
		modelName = "AK-12",
		-- Upside down: the magazine was taken for its top.
		modelRotation = Vector3.new(0, 0, 180),
		slot = Enums.Slot.Primary,
		class = "Rifle",
		fireMode = "Auto",

		--[[ 17 at 700: three to the chest of a Common where the M4A1 takes four, as the dearest
		     rifle should. ]]
		damage = 17,
		rpm = 700,
		pellets = 1,
		magSize = 30,
		reserveMax = 300,
		penetration = 2,
		penetrationFalloff = 0.62,

		falloffStart = 205,
		falloffEnd = 610,
		falloffMin = 0.64,
		maxRange = 1200,

		spreadHip = 2.6,
		spreadAim = 0.4,
		spreadMoving = 1.55,
		spreadMax = 6.8,
		bloomPerShot = 0.48,
		bloomRecovery = 6.2,

		recoilVertical = 1.3,
		recoilHorizontal = 0.45,
		recoilRecovery = 9.5,
		kickback = 0.22,

		reloadTime = 2.6,
		reloadPerShell = 0,
		drawTime = 0.52,
		aimTime = 0.23,

		walkSpeedScale = 0.95,
		aimWalkSpeedScale = 0.67,
		aimFov = 60,

		shakeMagnitude = 1.0,
		shakeRoughness = 11,
		tracerWidth = 0.062,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.4,
		shellEject = true,

		gibPower = 0.16,
		dismemberPower = 0.5,
		knockback = 20,
	},

	--[[ The angriest gun in the set. No automatic assault rifle hits harder, and it has
	     a vertical climb that will walk your sights off a target in half a
	     magazine. Fire it in threes and it is the best rifle in the game;
	     hold the trigger and it is the worst. ]]
	[Enums.Weapon.AKM] = {
		id = Enums.Weapon.AKM,
		displayName = "AKM",
		modelName = "AKM",
		slot = Enums.Slot.Primary,
		class = "Rifle",
		fireMode = "Auto",

		damage = 17,
		rpm = 600,
		pellets = 1,
		magSize = 30,
		reserveMax = 300,
		penetration = 2,
		penetrationFalloff = 0.65,

		falloffStart = 190,
		falloffEnd = 560,
		falloffMin = 0.62,
		maxRange = 1150,

		spreadHip = 3.0,
		spreadAim = 0.45,
		spreadMoving = 1.8,
		spreadMax = 7.5,
		bloomPerShot = 0.62,
		bloomRecovery = 5.5,

		recoilVertical = 1.85,
		recoilHorizontal = 0.62,
		recoilRecovery = 8.0,
		kickback = 0.3,

		reloadTime = 2.7,
		reloadPerShell = 0,
		drawTime = 0.55,
		aimTime = 0.25,

		walkSpeedScale = 0.94,
		aimWalkSpeedScale = 0.65,
		aimFov = 59,

		shakeMagnitude = 1.35,
		shakeRoughness = 11,
		tracerWidth = 0.065,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.7,
		shellEject = true,

		gibPower = 0.22,
		dismemberPower = 0.6,
		knockback = 24,
	},

	--[[ The only semi-automatic rifle in the roster, and that is the point of it
	     rather than a limitation. Every round is aimed, hits harder than the M4's,
	     and costs nothing in bloom because you cannot hold the trigger anyway. A
	     player who lands headshots is better served by this than by anything
	     automatic; a player who panics is not. ]]
	[Enums.Weapon.M16A4] = {
		id = Enums.Weapon.M16A4,
		displayName = "M16A4",
		modelName = "M16A4",
		slot = Enums.Slot.Primary,
		class = "Rifle",
		fireMode = "Semi",

		--[[ 21, which is one to the head of a Common and three to the chest, where every automatic of
		     its cartridge takes two and four. That is what it has for having to be clicked. ]]
		damage = 21,
		--[[ As fast as a finger, and it was 800, which is what this gun does when it is held down and
		     this one cannot be. Nothing changes in the hands. What does: the FIRE RATE bar tells the
		     truth, a clicking program gets no machine gun out of it, and in EVERY MAN FOR THEMSELVES,
		     where a gun's pace decides what one hit does, it takes nine good hits and not sixteen. ]]
		rpm = 450,
		pellets = 1,
		magSize = 30,
		reserveMax = 300,
		penetration = 2,
		penetrationFalloff = 0.62,

		falloffStart = 220,
		falloffEnd = 650,
		falloffMin = 0.64,
		maxRange = 1300,

		spreadHip = 2.4,
		spreadAim = 0.32,
		spreadMoving = 1.45,
		spreadMax = 6.0,
		bloomPerShot = 0.45,
		bloomRecovery = 7.0,

		recoilVertical = 1.05,
		recoilHorizontal = 0.34,
		recoilRecovery = 11.0,
		kickback = 0.18,

		reloadTime = 2.4,
		reloadPerShell = 0,
		drawTime = 0.5,
		aimTime = 0.22,

		walkSpeedScale = 0.96,
		aimWalkSpeedScale = 0.68,
		aimFov = 58,

		shakeMagnitude = 0.9,
		shakeRoughness = 12,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.25,
		shellEject = true,

		gibPower = 0.14,
		dismemberPower = 0.48,
		knockback = 18,
	},

	--[[ The 416 with the barrel cut down: everything the HK416A5 does, half a
	     step quicker to aim, half a step worse past a courtyard. It
	     is a sidegrade and priced as one — the roster is meant to have weapons you
	     pick because they suit you, not only weapons that are better. ]]
	[Enums.Weapon.HK416D] = {
		id = Enums.Weapon.HK416D,
		displayName = "HK416D",
		modelName = "HK416D",
		-- Built muzzle toward +Z, so it pointed at whoever held it.
		modelRotation = Vector3.new(0, 180, 0),
		slot = Enums.Slot.Primary,
		class = "Rifle",
		fireMode = "Auto",

		--[[ The HK416A5's own number: it is the same gun and the same cartridge. With more than that
		     the cheapest rifle on the shelf would beat the A5, which costs 2,000 more. ]]
		damage = 14,
		rpm = 800,
		pellets = 1,
		magSize = 30,
		reserveMax = 330,
		penetration = 2,
		penetrationFalloff = 0.62,

		--[[ It reached further than the longer A5, which is the wrong way round. ]]
		falloffStart = 180,
		falloffEnd = 540,
		falloffMin = 0.63,
		maxRange = 1250,

		spreadHip = 2.45,
		spreadAim = 0.36,
		spreadMoving = 1.5,
		spreadMax = 6.4,
		bloomPerShot = 0.42,
		bloomRecovery = 6.8,

		recoilVertical = 1.0,
		recoilHorizontal = 0.36,
		recoilRecovery = 10.8,
		kickback = 0.17,

		reloadTime = 2.45,
		reloadPerShell = 0,
		drawTime = 0.5,
		aimTime = 0.2,

		walkSpeedScale = 0.96,
		aimWalkSpeedScale = 0.68,
		aimFov = 60,

		shakeMagnitude = 0.88,
		shakeRoughness = 12,
		tracerWidth = 0.06,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.25,
		shellEject = true,

		gibPower = 0.13,
		dismemberPower = 0.46,
		knockback = 17,
	},

	--[[ A 7.62 battle rifle: the bridge between the assault rifles and the
	     marksman guns, and the only automatic weapon that punches through three
	     bodies. Twenty rounds and real climb are what it pays for that — it is not
	     a rifle you spray, it is one you fire in threes down a corridor full of
	     them. ]]
	[Enums.Weapon.HK417] = {
		id = Enums.Weapon.HK417,
		displayName = "HK417",
		modelName = "HK417",
		-- Built muzzle toward +Z, so it pointed at whoever held it.
		modelRotation = Vector3.new(0, 180, 0),
		slot = Enums.Slot.Primary,
		class = "Rifle",
		fireMode = "Auto",

		--[[ To the chest, three for a Common, five for a Reinforced one, eight for a Riot one and ten
		     for a Hunter; one to the head of a Common. While it fires it does an eighth more than the
		     M4A1, and it empties its twenty in two seconds: with the reload counted in the two come out
		     even. ]]
		damage = 21,
		rpm = 600,
		pellets = 1,
		magSize = 20,
		reserveMax = 220,
		penetration = 3,
		penetrationFalloff = 0.7,

		falloffStart = 260,
		falloffEnd = 800,
		falloffMin = 0.7,
		maxRange = 1600,

		spreadHip = 2.8,
		spreadAim = 0.4,
		spreadMoving = 1.7,
		spreadMax = 7.0,
		bloomPerShot = 0.6,
		bloomRecovery = 6.0,

		recoilVertical = 1.9,
		recoilHorizontal = 0.5,
		recoilRecovery = 9.0,
		kickback = 0.26,

		reloadTime = 2.7,
		reloadPerShell = 0,
		drawTime = 0.58,
		aimTime = 0.26,

		walkSpeedScale = 0.94,
		aimWalkSpeedScale = 0.65,
		aimFov = 56,

		shakeMagnitude = 1.15,
		shakeRoughness = 12,
		tracerWidth = 0.07,
		tracerColor = AMBER,
		muzzleFlashSize = 1.4,
		shellEject = true,

		gibPower = 0.2,
		dismemberPower = 0.6,
		knockback = 24,
	},

	--[[ The first of two light machine guns, and a genuinely new shape in the
	     roster: a hundred rounds means you do not stop, and not stopping is the
	     only answer to a horde that does not stop either. Everything else about it
	     is the bill for that. It is the least accurate thing you can carry from
	     the hip, the slowest to bring up, and when it finally runs dry you are
	     unarmed for five and a half seconds — which is longer than a Hunter needs
	     to cross a room. ]]
	[Enums.Weapon.M249] = {
		id = Enums.Weapon.M249,
		displayName = "M249",
		modelName = "M249",
		slot = Enums.Slot.Primary,
		class = "LMG",
		fireMode = "Auto",

		damage = 14,
		rpm = 800,
		pellets = 1,
		magSize = 100,
		reserveMax = 400,
		--[[ It went through one body more, and kept more in each, than the M4A1, which fires the same
		     round. With that both machine guns led the whole roster against a horde at every
		     distance. What they have now is the belt: nobody else fires for so long. ]]
		penetration = 2,
		penetrationFalloff = 0.6,

		falloffStart = 200,
		falloffEnd = 700,
		falloffMin = 0.6,
		maxRange = 1400,

		spreadHip = 3.6,
		spreadAim = 0.9,
		spreadMoving = 2.4,
		spreadMax = 8.5,
		bloomPerShot = 0.35,
		bloomRecovery = 5.0,

		recoilVertical = 1.15,
		recoilHorizontal = 0.55,
		recoilRecovery = 8.5,
		kickback = 0.2,

		--[[ A second more than it was. With the marksman rifles down, the two machine guns are
		     the most there is over a whole wave, by more than any class should be, and this is
		     where they pay: a belt, not a magazine. Nothing changes while it is firing. ]]
		reloadTime = 5.6,
		reloadPerShell = 0,
		drawTime = 0.8,
		aimTime = 0.34,

		walkSpeedScale = 0.9,
		aimWalkSpeedScale = 0.58,
		aimFov = 62,

		shakeMagnitude = 1.0,
		shakeRoughness = 13,
		tracerWidth = 0.065,
		tracerColor = AMBER,
		muzzleFlashSize = 1.5,
		shellEject = true,

		gibPower = 0.15,
		dismemberPower = 0.5,
		knockback = 20,
	},

	--[[ The other one, and the heavier answer: 7.62 at two thirds the rate. Where
	     the M249 wins by never stopping, this wins by what each round does on the
	     way through — nineteen a hit through three bodies is a wall of fire
	     that a horde walks into rather than through. Slowest weapon in the game to
	     raise, aim, move with and reload; there is no version of carrying it that
	     is not a commitment. ]]
	[Enums.Weapon.M60E4] = {
		id = Enums.Weapon.M60E4,
		displayName = "M60E4",
		modelName = "M60E4",
		slot = Enums.Slot.Primary,
		class = "LMG",
		fireMode = "Auto",

		damage = 19,
		rpm = 550,
		pellets = 1,
		magSize = 100,
		--[[ Three belts, not four. They are heavier than the M249's, and each round does more. ]]
		reserveMax = 300,
		penetration = 2,
		penetrationFalloff = 0.72,

		falloffStart = 220,
		falloffEnd = 750,
		falloffMin = 0.65,
		maxRange = 1500,

		spreadHip = 3.9,
		spreadAim = 1.0,
		spreadMoving = 2.6,
		spreadMax = 9.0,
		bloomPerShot = 0.4,
		bloomRecovery = 4.6,

		recoilVertical = 1.7,
		recoilHorizontal = 0.65,
		recoilRecovery = 7.8,
		kickback = 0.28,

		reloadTime = 6.0, -- a second more than it was, as the M249's
		reloadPerShell = 0,
		drawTime = 0.9,
		aimTime = 0.38,

		walkSpeedScale = 0.88,
		aimWalkSpeedScale = 0.55,
		aimFov = 62,

		shakeMagnitude = 1.3,
		shakeRoughness = 13,
		tracerWidth = 0.07,
		tracerColor = AMBER,
		muzzleFlashSize = 1.7,
		shellEject = true,

		gibPower = 0.22,
		dismemberPower = 0.62,
		knockback = 26,
	},

	--[[ A Mk 18 with glass on it. Semi-automatic, punches through two bodies,
	     and the scope pulls in far enough to make headshots across the map a
	     genuine option for someone holding the back of the group. ]]
	[Enums.Weapon.ScopedMk18] = {
		id = Enums.Weapon.ScopedMk18,
		displayName = "Scoped Mk-18",
		modelName = "Scoped Mk-18",
		slot = Enums.Slot.Primary,
		class = "Marksman",
		fireMode = "Semi",

		damage = 27,
		rpm = 380,
		pellets = 1,
		--[[ Twenty, as the other two that fire as you click: with thirty it would do more over a wave
		     than a machine gun. The rate is what it has, the one of them that keeps up with a
		     finger, and for that a Reinforced one takes two to the head. ]]
		magSize = 20,
		reserveMax = 240,
		penetration = 2,
		penetrationFalloff = 0.72,

		falloffStart = 320,
		falloffEnd = 1000,
		falloffMin = 0.8,
		maxRange = 1800,

		spreadHip = 3.6,
		spreadAim = 0.12,
		spreadMoving = 2.2,
		spreadMax = 8.0,
		-- A little of it is left at the pace a finger has, and it no longer grows from shot to shot.
		bloomPerShot = 0.9,
		bloomRecovery = 5.0,

		recoilVertical = 2.1,
		recoilHorizontal = 0.45,
		recoilRecovery = 7.0,
		kickback = 0.36,

		reloadTime = 2.6,
		reloadPerShell = 0,
		drawTime = 0.6,
		aimTime = 0.28,

		walkSpeedScale = 0.94,
		aimWalkSpeedScale = 0.58,
		aimFov = 40,

		shakeMagnitude = 1.5,
		shakeRoughness = 10,
		tracerWidth = 0.07,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.5,
		shellEject = true,

		gibPower = 0.3,
		dismemberPower = 0.8,
		knockback = 26,
	},

	--[[ Full-power 7.62 in a semi-automatic rifle. Two to the chest per Common, two to
	     the head for a Hunter, and four plain Commons whose heads line up fall to one
	     round: a corridor lined up correctly is a free multi-kill. The reward for being
	     the player who stops and aims, and only for that one: it is the slowest of the
	     three that fire as you click, and firing it faster than it settles opens the
	     cone until it hits nothing at a distance. ]]
	[Enums.Weapon.M1AEBR] = {
		id = Enums.Weapon.M1AEBR,
		displayName = "M1A EBR",
		modelName = "M1A EBR",
		-- Upside down: the magazine was taken for its top.
		modelRotation = Vector3.new(0, 0, 180),
		slot = Enums.Slot.Primary,
		class = "Marksman",
		fireMode = "Semi",

		--[[ 43 at 200. One to the head drops a plain Common and a Reinforced one as well (107), and two
		     to the chest a plain one. The rate is what keeps this from being the best at everything. ]]
		damage = 43,
		rpm = 200,
		pellets = 1,
		magSize = 20,
		reserveMax = 180,
		penetration = 3,
		penetrationFalloff = 0.8,

		falloffStart = 400,
		falloffEnd = 1400,
		falloffMin = 0.85,
		maxRange = 2200,

		spreadHip = 4.2,
		spreadAim = 0.06,
		spreadMoving = 2.5,
		spreadMax = 9.0,
		--[[ Down with the rate: fired as fast as it goes, the cone now just settles between two shots.
		     At 1.6 it opened further with every one, and this was the marksman rifle that did
		     worst at a hundred studs. ]]
		bloomPerShot = 1.25,
		bloomRecovery = 4.2,

		recoilVertical = 3.0,
		recoilHorizontal = 0.5,
		recoilRecovery = 6.0,
		kickback = 0.5,

		reloadTime = 3.0,
		reloadPerShell = 0,
		drawTime = 0.65,
		aimTime = 0.3,

		walkSpeedScale = 0.92,
		aimWalkSpeedScale = 0.55,
		aimFov = 34,

		shakeMagnitude = 1.95,
		shakeRoughness = 9,
		tracerWidth = 0.075,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 1.6,
		shellEject = true,

		gibPower = 0.45,
		dismemberPower = 0.95,
		knockback = 32,
	},

	--[[ The quick one, which is the whole argument against the M1A beside it: two to the
	     head for a Reinforced one instead of one, but it settles between shots, and you can
	     miss twice without it mattering. The one marksman weapon that can hold a
	     lane on its own. ]]
	[Enums.Weapon.MK11] = {
		id = Enums.Weapon.MK11,
		displayName = "MK11 Mod 0",
		modelName = "MK11 Mod 0",
		slot = Enums.Slot.Primary,
		class = "Marksman",
		fireMode = "Semi",

		--[[ 34: one to the head for a plain Common, and for three of them in a line (85, 66, 52). Much
		     more, with every shot through three more bodies, and it would be a rifle, a machine gun and a
		     sniper's rifle for the price of a carbine. ]]
		damage = 34,
		rpm = 260,
		pellets = 1,
		magSize = 20,
		reserveMax = 180,
		penetration = 3,
		penetrationFalloff = 0.78,

		falloffStart = 300,
		falloffEnd = 1000,
		falloffMin = 0.78,
		maxRange = 2000,

		spreadHip = 3.2,
		spreadAim = 0.16,
		spreadMoving = 2.2,
		spreadMax = 7.5,
		bloomPerShot = 0.9,
		bloomRecovery = 5.5,

		recoilVertical = 2.4,
		recoilHorizontal = 0.5,
		recoilRecovery = 8.0,
		kickback = 0.32,

		reloadTime = 2.8,
		reloadPerShell = 0,
		drawTime = 0.62,
		aimTime = 0.3,

		walkSpeedScale = 0.93,
		aimWalkSpeedScale = 0.6,
		aimFov = 44,

		shakeMagnitude = 1.4,
		shakeRoughness = 12,
		tracerWidth = 0.08,
		tracerColor = AMBER,
		muzzleFlashSize = 1.6,
		shellEject = true,

		gibPower = 0.3,
		dismemberPower = 0.75,
		knockback = 30,
	},

	--[[ Hits like nothing else its price, goes through two bodies, and wants its lever worked after every
	     shot: a hundred a minute and no more. Its eight go in one by one through the gate in its side, and
	     a shot breaks that off at any moment, as with the pump guns. "Pump" is what the game calls a gun
	     that is worked by hand between two shots; here it is the lever (Weapon/Guns/Levered). ]]
	[Enums.Weapon.LeverAction] = {
		id = Enums.Weapon.LeverAction,
		displayName = "Lever-Action",
		modelName = "Lever-Action",
		slot = Enums.Slot.Primary,
		class = "Marksman",
		fireMode = "Pump",

		--[[ 56: one to the chest of a plain Common, two to an arm or a leg; a Reinforced one takes two, or one
		     to the head. The second Common in a line gets just enough, and a third one is left with five. ]]
		damage = 56,
		rpm = 105,
		pellets = 1,
		magSize = 8,
		reserveMax = 96,
		penetration = 2,
		penetrationFalloff = 0.9,

		falloffStart = 220,
		falloffEnd = 700,
		falloffMin = 0.7,
		maxRange = 1500,

		spreadHip = 2.6,
		spreadAim = 0.25,
		spreadMoving = 1.6,
		spreadMax = 7,
		bloomPerShot = 1.4,
		bloomRecovery = 4.5,

		recoilVertical = 3,
		recoilHorizontal = 0.55,
		recoilRecovery = 7,
		kickback = 0.42,

		reloadTime = 0.5,
		reloadPerShell = 0.33,
		drawTime = 0.5,
		aimTime = 0.24,

		walkSpeedScale = 0.96,
		aimWalkSpeedScale = 0.66,
		aimFov = 52,

		shakeMagnitude = 1.6,
		shakeRoughness = 11,
		tracerWidth = 0.08,
		tracerColor = AMBER,
		muzzleFlashSize = 1.6,
		shellEject = true,

		gibPower = 0.3,
		dismemberPower = 0.7,
		knockback = 34,
	},

	--[[ One bolt, and then it is drawn again. It hits like a rifle's best shot once in two seconds, so it loses to
	     every one of them in the open; and nobody hears it. A nest sleeps on, the horde does not come for
	     it, and a doorway with three in a row is one shot. `quiet` is its own here and not a suppressor's. ]]
	[Enums.Weapon.Crossbow] = {
		id = Enums.Weapon.Crossbow,
		displayName = "Crossbow",
		modelName = "Crossbow",
		slot = Enums.Slot.Primary,
		class = "Marksman",
		fireMode = "Semi",

		--[[ 95: one to the chest of a plain Common, and two to an arm; a Reinforced one is left with five. The
		     two behind the first get 86 and 77, which is enough for either. Never a Tank or a Witch and
		     somebody behind them: it stays in those (`boltStops`). ]]
		damage = 95,
		rpm = 120,
		pellets = 1,
		magSize = 1,
		reserveMax = 60,
		penetration = 2,
		penetrationFalloff = 0.9,
		boltStops = true,

		falloffStart = 160,
		falloffEnd = 520,
		falloffMin = 0.75,
		maxRange = 900,

		spreadHip = 2.4,
		spreadAim = 0.12,
		spreadMoving = 1.8,
		spreadMax = 6,
		bloomPerShot = 1,
		bloomRecovery = 5,

		recoilVertical = 0.9,
		recoilHorizontal = 0.2,
		recoilRecovery = 9,
		kickback = 0.18,

		reloadTime = 1.5,
		reloadPerShell = 0,
		drawTime = 0.55,
		aimTime = 0.27,

		walkSpeedScale = 0.97,
		aimWalkSpeedScale = 0.68,
		aimFov = 50,
		quiet = 0.05,

		shakeMagnitude = 0.4,
		shakeRoughness = 8,
		tracerWidth = 0.05,
		tracerColor = Color3.fromRGB(214, 204, 186),
		muzzleFlashSize = 0,
		shellEject = false,

		gibPower = 0.1,
		dismemberPower = 0.3,
		knockback = 26,
	},

	--[[ Bolt-action, in a game about being surrounded — which sounds like a joke
	     and is the most demanding weapon here. Fifty rounds a minute is one shot
	     roughly every second and a bit, and it has five before a reload. What it
	     buys is the hardest bullet you can buy and a round that goes through
	     more than any other: 130 to the chest and 325 to the head. A Hunter, a Jockey or a
	     Tongue does not survive one to the head where you are alone, and takes one and a
	     little more with a team (GameModeConfig.SpecialHealth); a Boomer or a Spitter
	     mostly drops to one in the chest. It is the gun for whoever does the specials while
	     somebody else does the horde.

	     Fifty RPM is the fire mode. There is no "Bolt" in FireMode and there does
	     not need to be — a Semi that can only be fired once a second IS a bolt
	     gun from the player's side of the screen, and inventing a fourth mode
	     would mean every service that switches on one growing a branch that
	     behaves exactly like Semi. ]]
	[Enums.Weapon.M24] = {
		id = Enums.Weapon.M24,
		displayName = "M24 Sniper",
		modelName = "M24 Sniper",
		-- Built muzzle toward +Z, so it pointed at whoever held it.
		modelRotation = Vector3.new(0, 180, 0),
		slot = Enums.Slot.Primary,
		class = "Marksman",
		fireMode = "Semi",

		--[[ 130, three times what any other rifle does. A head shot (325) is worth a Hunter, a Jockey or a
		     Tongue, and leaves a Charger standing (500), which a second one ends. One to the chest drops a
		     Reinforced one. At 95 none of that was so, and there was nothing this was the right answer to;
		     it went up with the health the specials got (alpha 79y). ]]
		damage = 130,
		rpm = 50,
		pellets = 1,
		magSize = 5,
		reserveMax = 60,
		--[[ Five bodies in a line, one more than any other rifle. Once a second is worth lining up. ]]
		penetration = 4,
		penetrationFalloff = 0.85,

		falloffStart = 350,
		falloffEnd = 1200,
		falloffMin = 0.85,
		maxRange = 2400,

		spreadHip = 4.2,
		spreadAim = 0.1,
		spreadMoving = 3.0,
		spreadMax = 8.0,
		bloomPerShot = 1.2,
		bloomRecovery = 4.0,

		recoilVertical = 3.2,
		recoilHorizontal = 0.5,
		recoilRecovery = 6.5,
		kickback = 0.45,

		reloadTime = 3.2,
		reloadPerShell = 0,
		drawTime = 0.75,
		aimTime = 0.38,

		walkSpeedScale = 0.92,
		aimWalkSpeedScale = 0.55,
		aimFov = 36,
		scope = "MilDot",

		shakeMagnitude = 1.8,
		shakeRoughness = 12,
		tracerWidth = 0.09,
		tracerColor = AMBER,
		muzzleFlashSize = 1.8,
		shellEject = true,

		gibPower = 0.35,
		dismemberPower = 0.85,
		knockback = 36,
	},

	--[[
		THE MELEE LADDER

		Six weapons handled by MeleeService rather than the ballistics path, so
		the round-related fields on all of them are unused. What they share:
		no ammo, no reload, no recoil, faster movement than any gun, and a swing
		that one-shots a Common wherever it lands. What separates them is two
		numbers, and the six sit on a curve rather than a line because of it.

		── THE TWO NUMBERS ──────────────────────────────────────────────────────
		`damage` decides what a swing does to a SPECIAL. Against a 50-health
		Common it is decoration — every melee in the game deletes one at any
		value above 50, including a 3.2x elite at 160 — so damage is entirely a
		statement about Hunters, Chargers, Witches and Tanks.

		`penetration` decides what a swing does to a CROWD. MeleeService reads it
		as how many bodies one arc goes through, and since each of those bodies
		dies, penetration x rate IS the weapon's kills per second against a
		horde. The five on the Dollars shelf run 1 to 5 with no two sharing a
		value — knife 1, pipe 2, machete 3, axe 4, bat 5 — and audit.py check 23
		fails the build if two ever collide, which is how the axe and the machete
		were caught both sitting on 3. The Classic Sword sits on 1 alongside the
		knife on purpose and is exempt; see the last section.

		── WHERE EACH ONE LANDS ─────────────────────────────────────────────────
		Single-target is damage x rpm/60. Crowd is penetration x rpm/60.

		                 price   single   crowd   reach   speed   knock
		  Knife           free      213    2.50      11    1.10      18
		  Baseball Bat   1,400      127    7.92      16    1.06      62
		  Lead Pipe      1,800      253    2.67      14    1.04      44
		  Machete        2,400      225    5.00      16    1.06      26
		  Fire Axe       3,200      274    4.13      17    1.02      34
		  Classic Sword   pass      245    2.33      12    1.10      18

		── AND WHY THE SINGLE-TARGET COLUMN WAS CUT ─────────────────────────────
		Those numbers used to run 301 to 620, and the whole column was wrong for
		one reason nothing in this file was measuring: MELEE DOES NOT RELOAD.

		A gun's damage per second is a burst figure that a magazine interrupts.
		Counted honestly — magazine, then reload, then magazine — the best gun in
		the game sustained 161 then and a rifle about 130. The Fire Axe sustained 620,
		because there is nothing to interrupt. So the best melee was far past the
		best GUN at the one job melee is not supposed to be for, while also being
		the answer to crowds, while also never running out of ammunition.

		It showed up at the top of the roster as well: a 600-damage axe deleted a
		450-health Charger in ONE swing, which made the paragraph above about
		damage being "a statement about Chargers" say something nobody intended.

		The column is now scaled so the best melee sustains 274. The guns lost a third
		after that, so it is two and a half times the best gun (113) and three times a
		rifle. On paper. A swing needs the thing within arm's reach, and everything
		worth 274 a second hits back there; on the bosses the team stands and fights it
		is half (GameConfig.BossBladeScale), and nobody stands beside a Tank for the
		half minute an axe needs. The getting in and the getting out again are not in the
		number. A rifle does its 95 from across the room.

		CROWD IS UNTOUCHED, and that is the point of doing it this way. `rpm` and
		`penetration` did not move, and every melee still one-shots a Common at
		any value over 50 — so the horde column above is the same number it was,
		and melee's actual identity is exactly as strong as it was yesterday. The
		only thing that changed is how fast a melee kills ONE big thing.

		── WHY IT WAS RETUNED ───────────────────────────────────────────────────
		The previous numbers put the free knife at 650 single-target — the
		highest of any melee in the game — and the 3,200 fire axe at 385, the
		lowest. Two of the four paid melees were then strictly dominated: the
		Lead Pipe lost to the free Knife on both axes at once, and the Fire Axe
		lost to the cheaper Machete on both. A player who worked out the table
		was correct to never buy either, and a price ladder nobody climbs is not
		an economy.

		The rule the six now hold to: no weapon may be worse than a cheaper one
		on EVERY axis. Each of them gives something up. The bat cannot hurt a
		special. The pipe cannot clear a room. The knife gives up reach and the
		axe gives up your legs. Whichever you carry, something in the game is
		about to be the wrong answer to it, and that is the point.

		── THE SWORD IS THE ONE THAT COSTS MONEY ────────────────────────────────
		A Robux weapon is meant to sit BESIDE the roster rather than on top of
		it, so sharing the knife's single-target niche is the point and the
		uniqueness rule above does not apply to it. What DOES apply is the
		harder one: it sits under the Lead Pipe on single-target, under
		everything but the bat on crowd, and four studs short of the machete's
		reach. Check 23 fails the build the day a passOnly melee tops the
		Dollars shelf on damage per second, because the day that happens a
		hundred Robux has bought past an economy the round loop exists to make
		you earn. It was 750 before this pass — the highest of any melee in the
		game — which is exactly the bug that rule now catches.
	]]

	--[[ Takes heads off cleanly and moves you faster than any gun does. To use
	     it you have to be inside claw range, which is the entire balance. The
	     generalist of the six: three bodies an arc, sixteen studs of reach, and
	     enough damage that a Hunter is two swings rather than four. ]]
	[Enums.Weapon.Machete] = {
		id = Enums.Weapon.Machete,
		displayName = "Machete",
		modelName = "Machete",
		-- One mesh with its tip at the back: the alpha65 pictures show a hand on the blade.
		modelRotation = Vector3.new(0, 180, 0),
		-- Built 4.1 long, most of a survivor's height. A little longer than the Combat Knife.
		worldLength = 3.2,
		slot = Enums.Slot.Melee,
		class = "Melee",
		fireMode = "Melee",

		damage = 135,
		rpm = 100,
		pellets = 1,
		magSize = 0,
		reserveMax = 0,
		penetration = 3,
		penetrationFalloff = 0.9,

		falloffStart = 12,
		falloffEnd = 16,
		falloffMin = 1.0,
		maxRange = 16,

		spreadHip = 0,
		spreadAim = 0,
		spreadMoving = 0,
		spreadMax = 0,
		bloomPerShot = 0,
		bloomRecovery = 0,

		recoilVertical = 0,
		recoilHorizontal = 0,
		recoilRecovery = 0,
		kickback = 0.3,

		reloadTime = 0,
		reloadPerShell = 0,
		drawTime = 0.3,
		aimTime = 0.1,

		walkSpeedScale = 1.06,
		aimWalkSpeedScale = 1.0,
		aimFov = 70,

		shakeMagnitude = 1.1,
		shakeRoughness = 7,
		tracerWidth = 0,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 0,
		shellEject = false,

		gibPower = 0.2,
		dismemberPower = 1.0,
		knockback = 26,
	},

	--[[ Slow and enormous. One swing takes a Common apart at the shoulder and
	     keeps going into the three behind it, and 600 damage is a dead Hunter,
	     a dead Jockey and half a Witch. The heaviest thing here, the longest
	     reach in the game, and the one most likely to get you killed if you
	     miss — a whiffed axe is most of a second you do not have. ]]
	[Enums.Weapon.FireAxe] = {
		id = Enums.Weapon.FireAxe,
		displayName = "Fire Axe",
		modelName = "Fire Axe",
		-- The blade hangs down and the pick stands up, as the alpha63 pictures show.
		modelRotation = Vector3.new(0, 0, 90),
		slot = Enums.Slot.Melee,
		class = "Melee",
		fireMode = "Melee",

		damage = 265,
		rpm = 62,
		pellets = 1,
		magSize = 0,
		reserveMax = 0,
		-- Bodies per arc, not armour piercing. See THE MELEE LADDER above.
		penetration = 4,
		penetrationFalloff = 0.9,

		falloffStart = 13,
		falloffEnd = 17,
		falloffMin = 1.0,
		maxRange = 17,

		spreadHip = 0,
		spreadAim = 0,
		spreadMoving = 0,
		spreadMax = 0,
		bloomPerShot = 0,
		bloomRecovery = 0,

		recoilVertical = 0,
		recoilHorizontal = 0,
		recoilRecovery = 0,
		kickback = 0.5,

		reloadTime = 0,
		reloadPerShell = 0,
		drawTime = 0.3,
		aimTime = 0.1,

		walkSpeedScale = 1.02,
		aimWalkSpeedScale = 1.0,
		aimFov = 70,

		shakeMagnitude = 1.5,
		shakeRoughness = 7,
		tracerWidth = 0,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 0,
		shellEject = false,

		gibPower = 0.55,
		dismemberPower = 1.0,
		knockback = 34,
	},

	--[[ No edge, so nothing comes off — but it sends them. The bat is the
	     crowd-control melee: five bodies an arc, the hardest knockback in the
	     game, and the ones it hits land on the ones behind them. It pays for
	     that with the lowest damage of the six — swinging a bat at a Charger is
	     a decision you get to make exactly once. ]]
	[Enums.Weapon.BaseballBat] = {
		id = Enums.Weapon.BaseballBat,
		displayName = "Baseball Bat",
		modelName = "Baseball Bat",
		slot = Enums.Slot.Melee,
		class = "Melee",
		fireMode = "Melee",

		damage = 80,
		rpm = 95,
		pellets = 1,
		magSize = 0,
		reserveMax = 0,
		-- Bodies per arc, not armour piercing. See THE MELEE LADDER above.
		penetration = 5,
		penetrationFalloff = 0.9,

		falloffStart = 12,
		falloffEnd = 16,
		falloffMin = 1.0,
		maxRange = 16,

		spreadHip = 0,
		spreadAim = 0,
		spreadMoving = 0,
		spreadMax = 0,
		bloomPerShot = 0,
		bloomRecovery = 0,

		recoilVertical = 0,
		recoilHorizontal = 0,
		recoilRecovery = 0,
		kickback = 0.35,

		reloadTime = 0,
		reloadPerShell = 0,
		drawTime = 0.3,
		aimTime = 0.1,

		walkSpeedScale = 1.06,
		aimWalkSpeedScale = 1.0,
		aimFov = 70,

		shakeMagnitude = 1.2,
		shakeRoughness = 7,
		tracerWidth = 0,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 0,
		shellEject = false,

		gibPower = 0.15,
		dismemberPower = 0.0,
		knockback = 62,
	},

	--[[ Heavy and short. Two bodies an arc where the bat takes five, and more
	     than twice the damage into each of them — the one to carry if what
	     keeps killing you is a Hunter rather than a crowd. It will not clear a
	     doorway and is not meant to. ]]
	[Enums.Weapon.LeadPipe] = {
		id = Enums.Weapon.LeadPipe,
		displayName = "Lead Pipe",
		modelName = "Pipe",
		slot = Enums.Slot.Melee,
		class = "Melee",
		fireMode = "Melee",

		damage = 190,
		rpm = 80,
		pellets = 1,
		magSize = 0,
		reserveMax = 0,
		-- Bodies per arc, not armour piercing. See THE MELEE LADDER above.
		penetration = 2,
		penetrationFalloff = 0.9,

		falloffStart = 10,
		falloffEnd = 14,
		falloffMin = 1.0,
		maxRange = 14,

		spreadHip = 0,
		spreadAim = 0,
		spreadMoving = 0,
		spreadMax = 0,
		bloomPerShot = 0,
		bloomRecovery = 0,

		recoilVertical = 0,
		recoilHorizontal = 0,
		recoilRecovery = 0,
		kickback = 0.4,

		reloadTime = 0,
		reloadPerShell = 0,
		drawTime = 0.3,
		aimTime = 0.1,

		walkSpeedScale = 1.04,
		aimWalkSpeedScale = 1.0,
		aimFov = 70,

		shakeMagnitude = 1.3,
		shakeRoughness = 7,
		tracerWidth = 0,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 0,
		shellEject = false,

		gibPower = 0.3,
		dismemberPower = 0.35,
		knockback = 44,
	},

	--[[ The fastest swing in the game and the shortest reach in it. Half again
	     the machete's rate, one body at a time, and you have to be close enough
	     that being wrong about the timing is fatal. It is free, it is the most
	     mobile thing in the roster, and every weapon above it on the shelf
	     beats it at something — which is what a starting weapon is for. ]]
	[Enums.Weapon.Knife] = {
		id = Enums.Weapon.Knife,
		displayName = "Combat Knife",
		modelName = "Knife",
		slot = Enums.Slot.Melee,
		class = "Melee",
		fireMode = "Melee",

		damage = 85,
		rpm = 150,
		pellets = 1,
		magSize = 0,
		reserveMax = 0,
		-- Bodies per arc, not armour piercing. See THE MELEE LADDER above.
		penetration = 1,
		penetrationFalloff = 0.9,

		falloffStart = 7,
		falloffEnd = 11,
		falloffMin = 1.0,
		maxRange = 11,

		spreadHip = 0,
		spreadAim = 0,
		spreadMoving = 0,
		spreadMax = 0,
		bloomPerShot = 0,
		bloomRecovery = 0,

		recoilVertical = 0,
		recoilHorizontal = 0,
		recoilRecovery = 0,
		kickback = 0.2,

		reloadTime = 0,
		reloadPerShell = 0,
		drawTime = 0.3,
		aimTime = 0.1,

		walkSpeedScale = 1.1,
		aimWalkSpeedScale = 1.0,
		aimFov = 70,

		shakeMagnitude = 0.7,
		shakeRoughness = 7,
		tracerWidth = 0,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 0,
		shellEject = false,

		gibPower = 0.1,
		dismemberPower = 0.85,
		knockback = 18,
	},
	--[[
		The flamethrower. Not sold anywhere, and the only weapon in the game whose
		damage is mostly what happens after it hits.

		── WHY IT IS AN "AUTO" AND NOT A FIFTH FIRE MODE ────────────────────────
		A continuous stream sounds like new machinery and is not. Twelve pellets a
		shot at 600rpm inside a 22-degree cone that stops at 42 studs IS a cone of
		fire, drawn by the tracer pool that already exists, hit-tested by the
		ballistics that already exist, and falling off at a range the config
		already understands. A fifth firing path would have bought a slightly
		better-looking flame and a second copy of every hit rule.

		── THE DAMAGE IS DELIBERATELY BAD ──────────────────────────────────────
		2 per pellet, eight pellets, ten times a second: 160 a second against a
		body that is touching you. A pump shotgun does 120 to 125 and the M249 does
		187, so this is a middling close-range weapon measured the way weapons are
		usually measured — and by 42 studs falloffMin has taken it to 24.

		That is correct, and it is worth stating because the first version of
		these numbers was 480 and quietly made a vault reward the best gun in the
		building. The number that matters is `ignites`: a burning Common takes
		25-45 a second until it dies whatever you do next, and eight pellets
		cannot stack that because InfectedService:ignite refuses a body already
		alight. The weapon's job is to set a crowd on fire and get out of the way,
		not to kill the thing in front of it.

		It cannot light a boss — DamageService refuses that for the same reason
		the Incendiary requisition does, and the Apex is why.

		── AND IT HOLDS 100 WITH NO RESERVE ────────────────────────────────────
		A tank of fuel, and when it is gone it is gone: there is no flamethrower
		ammunition anywhere in the game and an ammo crate will not refill it. One
		vault, one tank, and the decision of which wave to spend it on.
	]]
	[Enums.Weapon.Flamethrower] = {
		id = Enums.Weapon.Flamethrower,
		displayName = "Flamethrower",
		modelName = "Flamethrower",
		--[[ Backwards and upside down: in the tester's photos the perforated nozzle was
		     behind its owner's back, and the canister, the trigger and the pistol
		     grip stood up out of the tubes. ]]
		modelRotation = Vector3.new(180, 0, 0),
		slot = Enums.Slot.Primary,
		class = "Special",
		fireMode = "Auto",

		damage = 2,
		rpm = 600,
		--[[ Eight, not twelve. The cone reads the same and the arithmetic does
		     not: see the header for what twelve did. ]]
		pellets = 8,
		--[[ Ten seconds of fuel at 600rpm, and no way to get more. A burst of
		     power you found once, spent on the wave you chose. ]]
		magSize = 100,
		--[[ Nothing. See the header: an ammo crate refills a reserve, and a
		     flamethrower that could be topped up at a crate would be a permanent
		     upgrade rather than a thing you found once. ]]
		reserveMax = 0,
		penetration = 3,
		penetrationFalloff = 1.0,

		--[[ Falls off almost immediately and is worthless past forty studs. Fire
		     is a room-clearing weapon and a flamethrower that reached across a
		     street would replace every other primary. ]]
		falloffStart = 18,
		falloffEnd = 42,
		falloffMin = 0.15,
		maxRange = 42,

		--[[ A wide cone rather than a spread. Aiming does not tighten it much,
		     because pointing a flamethrower carefully is not a skill the weapon
		     has — the cone IS the weapon. ]]
		spreadHip = 11.0,
		spreadAim = 8.0,
		spreadMoving = 12.0,
		spreadMax = 13.0,
		bloomPerShot = 0.0,
		bloomRecovery = 8.0,

		--[[ Almost no recoil. There is no bullet leaving it, and a kick would
		     make the one thing it does — hold a cone on a doorway — fight the
		     player holding it. ]]
		recoilVertical = 0.12,
		recoilHorizontal = 0.06,
		recoilRecovery = 12.0,
		kickback = 0.05,

		reloadTime = 4.2,
		reloadPerShell = 0,
		drawTime = 1.0,
		aimTime = 0.4,

		walkSpeedScale = 0.9,
		aimWalkSpeedScale = 0.6,
		aimFov = 68,

		shakeMagnitude = 0.35,
		shakeRoughness = 6,
		--[[ Fat, short and orange. Eight of these a shot inside a 22-degree cone
		     is what makes the tracer pool read as fire rather than as gunfire. ]]
		tracerWidth = 0.5,
		tracerColor = FLAME,
		muzzleFlashSize = 2.4,
		shellEject = false,

		--[[ It sets things alight and it does not blow them apart. A body that
		     burned to death should be a charred body, which is what GoreConfig
		     already draws for a burn kill. ]]
		gibPower = 0.0,
		dismemberPower = 0.0,
		knockback = 4,

		--[[ The whole point of the weapon, and the one line that makes it one.
		     See DamageService: the same ignite the molotov uses. ]]
		ignites = true,

		--[[ Never on a shop shelf and never on an item pad. It exists in exactly
		     one place — the floor of the vault — and putting it anywhere else
		     would undo the reason anybody solves the puzzle. ]]
		placeable = false,
		floorOnly = true,
		price = 0,
	},

	--[[
		The other end of the same idea, and deliberately nothing like it.

		Zombieville's loot room pays out a special the way Clinton's vault does,
		and the temptation was to give it a second flamethrower with a blue
		tracer. That would be one weapon printed twice: found the same way, spent
		the same way, and worth going back for exactly as often.

		So it is built against the flamethrower rather than from it. The
		flamethrower is a WIDE, SHORT cone whose damage mostly happens after the
		trigger comes up — you paint a doorway and walk away. This is a NARROW,
		LONG bolt whose damage all happens at once, and its trick is that it goes
		THROUGH: penetration six with a gentle falloff means two shots down a
		corridor kill the first four in it, and two shots into an open street kill
		whatever the first body was standing in front of.

		Which is why one is Clinton's and one is Zombieville's. A cone is worth
		having in a building full of doorways; a line is worth having on a street
		with a sightline. Take the wrong one to the wrong map and it is merely a
		gun.

		Same distribution rules as the flamethrower, for the same reasons:
		floorOnly so the Director never leaves one lying about, reserveMax zero so
		a crate cannot top it up, and no shop row. Found once a round, in one
		room, behind five generators.
	]]
	[Enums.Weapon.TeslaRifle] = {
		id = Enums.Weapon.TeslaRifle,
		displayName = "Tesla Rifle",
		modelName = "Tesla Rifle",
		slot = Enums.Slot.Primary,
		class = "Special",
		--[[ Auto, but at a quarter of the flamethrower's rate. Held down it is a
		     rhythm of cracks rather than a stream, which is the difference
		     between a weapon you sweep and a weapon you aim. ]]
		fireMode = "Auto",

		--[[ It charges before the first shot. A third of a second, which is
		     almost exactly one of this weapon's own shot intervals — so a cold
		     start costs you one crack and nothing else — and the charge then
		     stays up for two seconds, which is five intervals and enough to pace
		     your shots deliberately without going cold.

		     This is the one thing that stops penetration six being simply the
		     best gun in the game. Everything else here is a sidegrade against the
		     flamethrower; the spool is the price of a bolt that goes down a whole corridor,
		     and it is paid at the moment a player would most like not to pay
		     it — the instant the corridor lines up. See WeaponConfig's type for
		     why it decays rather than being a flat tax or a one-off. ]]
		spinUp = 0.33,
		spinHold = 2.0,

		--[[ Forty is one bolt to the head of a Common or two to the chest, and the second
		     one drops the three behind it as well; the last of a line takes three. A gun
		     behind five generators must not do less than the pistol everybody has. It
		     sounds strong until you notice there are only forty of them and no way to
		     get a forty-first. See magSize. ]]
		damage = 40,
		rpm = 165,
		--[[ One. The arc is a line, not a cone — everything this weapon does that
		     is interesting is in `penetration` below, and a second pellet would
		     turn a bolt into a spray and undo the whole point of it. ]]
		pellets = 1,
		--[[ Forty arcs and no reserve, which at 165rpm is about fifteen seconds of
		     held trigger. Same bargain the flamethrower strikes: a burst of power
		     you found once and spend on the wave you choose. ]]
		magSize = 40,
		reserveMax = 0,
		--[[ The weapon. Six bodies deep with only a gentle taper, so a bolt fired
		     into a queue hurts the whole queue — no other gun reaches past five, and
		     the RPG-7 that does it by explosion cannot do it down a
		     corridor without killing the person holding it. ]]
		penetration = 6,
		penetrationFalloff = 0.88,

		--[[ Reaches, and then stops dead. Longer than the flamethrower by a
		     street and shorter than a rifle by half of one: this is a weapon for
		     the length of a Zombieville block, and a Tesla Rifle that could
		     answer a marksman across the map would be a marksman rifle that also
		     penetrates six. ]]
		falloffStart = 45,
		falloffEnd = 130,
		falloffMin = 0.55,
		maxRange = 190,

		--[[ Almost none, and aiming removes what is left. A bolt of electricity
		     does not have a shot group, and a player who lines five bodies up has
		     earned the shot landing where they put it. ]]
		spreadHip = 1.1,
		spreadAim = 0.0,
		spreadMoving = 1.8,
		spreadMax = 3.0,
		bloomPerShot = 0.35,
		bloomRecovery = 6.0,

		--[[ A hard snap rather than a climb. It kicks once per crack and settles
		     before the next one, which is what makes the slow rate read as weight
		     instead of as sluggishness. ]]
		recoilVertical = 0.9,
		recoilHorizontal = 0.25,
		recoilRecovery = 9.0,
		kickback = 0.5,

		reloadTime = 3.6,
		reloadPerShell = 0,
		drawTime = 0.95,
		aimTime = 0.35,

		walkSpeedScale = 0.92,
		aimWalkSpeedScale = 0.62,
		aimFov = 66,

		shakeMagnitude = 0.5,
		shakeRoughness = 8,
		--[[ Thin, long and pale blue. The flamethrower's tracer is fat and short
		     because it is drawing fire; this one is drawing a line through six
		     people, and the line IS the feedback for a weapon whose whole appeal
		     is what it hit behind what you aimed at. ]]
		tracerWidth = 0.22,
		tracerColor = ARC,
		muzzleFlashSize = 1.6,
		--[[ Nothing is ejected. There is no cartridge. ]]
		shellEject = false,

		--[[ It cooks rather than tears. Electrocution leaves a body, so there is
		     no gib and no dismemberment — and no ignite either, which is the one
		     line that would have made it the flamethrower again. ]]
		gibPower = 0.0,
		dismemberPower = 0.0,
		--[[ A jolt. Enough to stagger the front of a queue backwards into the
		     rest of it, which is a real tactical difference from fire and costs
		     nothing to anyone standing behind the shooter. ]]
		knockback = 14,

		--[[ Never on a shelf, never on a pad, never in the shop. It exists on the
		     floor of the loot room and nowhere else, and every round the team
		     wants one they walk the five generators again. ]]
		placeable = false,
		floorOnly = true,
		price = 0,
	},

	--[[
		── THE FLINTLOCK ────────────────────────────────────────────────────────
		The Backrooms' loot-room special, and the third weapon in the game you
		can only find.

		── IT IS THE OPPOSITE OF THE OTHER TWO ─────────────────────────────────
		The flamethrower is a cone you sweep and the Tesla Rifle is a line you
		hold down; both are weapons whose skill is in where you point a stream.
		This one has no stream. It fires once, enormously, and then you stand in
		a corridor for a second and a half.

		That is the map, not a handicap. The Backrooms is long identical halls
		where you hear a thing before you see it, and the interesting question
		here is not "where do I sweep" but "do I take this shot or the next one".
		Nothing else in the roster asks it: every other weapon in the game
		answers a mistake by firing again.

		── AND IT DOES NOT RELOAD ──────────────────────────────────────────────
		Eight balls, `reserveMax = 0`, and that is the whole of it — the same
		bargain the other two loot weapons strike, and the reason all three say
		it the same way. An ammo crate tops a reserve up to `reserveMax` and
		nothing else does, so a zero there is the one setting that makes a weapon
		genuinely finite. A found weapon that a crate could refill is a found
		weapon you keep, and then the loot room is a shop.

		So there is no reload animation and there never will be. What sells the
		muzzleloading is `rpm`: 40 is a shot every 1.5 seconds, which is a
		deliberate pause between every trigger pull rather than a magazine you
		swap at the end of eight.
	]]
	[Enums.Weapon.FlintLock] = {
		id = Enums.Weapon.FlintLock,
		displayName = "FlintLock",
		modelName = "FlintLock",
		-- Its trigger guard was on top and its hammer hung below.
		modelRotation = Vector3.new(0, 0, 180),
		slot = Enums.Slot.Primary,
		class = "Special",
		--[[ Semi, and it is the only one of the three loot weapons that is.
		     Auto on a weapon that fires every 1.5 seconds would be a held
		     trigger emptying the whole thing into the first body, which is the
		     one outcome this design is against. ("Single" was not a mode the
		     code knows; it only ever behaved as Semi.) ]]
		fireMode = "Semi",

		--[[ One ball to the head (450) drops a Hunter, a Jockey or a Tongue even beside a full
		     team, and leaves a Charger next to nothing, within the 30 studs before it falls
		     off. To the chest the first three take two and he takes three, with the second and
		     a half this takes to be ready again in between. Eight balls and no refill: they are
		     eight specials for whoever aims them, and that is a reward worth throwing
		     four breakers for. ]]
		damage = 180,
		--[[ One ball. A blunderbuss firing shot would be a third shotgun and the
		     game already has five; everything interesting here is in the fact
		     that it is one projectile that has to be pointed. ]]
		pellets = 1,
		rpm = 40,
		--[[ Eight, and nowhere to get a ninth. See the header. ]]
		magSize = 8,
		reserveMax = 0,
		--[[ Three bodies, at the roster's ceiling for anything that is not the
		     Tesla Rifle — a lead ball through a queue in a corridor. It taper
		     harder than the Tesla's does, because six-deep with a gentle taper
		     is that weapon's whole identity and this one should not be a slower
		     version of it. ]]
		penetration = 3,
		penetrationFalloff = 0.8,

		--[[ A smoothbore reaches and then stops being accurate rather than
		     stopping dead. Longer than the flamethrower by a corridor and
		     shorter than a rifle, which on this map is exactly the length of a
		     hall you can see down. ]]
		falloffStart = 30,
		falloffEnd = 110,
		falloffMin = 0.5,
		maxRange = 170,

		--[[ Wide from the hip and nearly true when aimed, which is the widest
		     gap in the roster. It is a two-hundred-year-old barrel: pointed
		     casually it is a suggestion, and braced it goes where you put it.
		     One shot per 1.5 seconds means a player has the time to aim, so the
		     weapon is allowed to insist that they do. ]]
		spreadHip = 3.2,
		spreadAim = 0.25,
		spreadMoving = 4.0,
		spreadMax = 5.5,
		--[[ Bloom is nearly irrelevant at this rate — the barrel has 1.5 seconds
		     to settle between shots — so it is set high and recovers fast, which
		     punishes only the player who tries to click through the cooldown. ]]
		bloomPerShot = 1.2,
		bloomRecovery = 5.0,

		--[[ The hardest kick in the game, and it has a second and a half to come
		     back down. Everything else in the roster tunes recoil so a burst
		     stays controllable; this one has no burst, so the kick can be what a
		     hand cannon's kick should be. ]]
		recoilVertical = 4.2,
		recoilHorizontal = 0.6,
		recoilRecovery = 7.0,
		--[[ The camera carries the hard kick (recoilVertical above). The
		     viewmodel's kickback is studs toward the eye, and at 2.0 it drove
		     the gun back through the camera on every hip shot. ]]
		kickback = 0.9,

		--[[ Never runs — there is no reserve to reload from — but it is a real
		     number rather than a zero, so a future round that hands one out with
		     spare shot does not inherit an instant reload nobody chose. ]]
		reloadTime = 4.2,
		reloadPerShell = 0,
		drawTime = 1.15,
		aimTime = 0.45,

		walkSpeedScale = 0.93,
		aimWalkSpeedScale = 0.6,
		aimFov = 62,

		--[[ The biggest muzzle flash and the heaviest shake in the game, because
		     the one thing this weapon has to sell in the moment it goes off is
		     that it went off. ]]
		shakeMagnitude = 0.8,
		shakeRoughness = 9,
		tracerWidth = 0.16,
		tracerColor = Color3.fromRGB(255, 236, 190),
		muzzleFlashSize = 2.6,
		--[[ Nothing is ejected. The ball and the powder went in the front. ]]
		shellEject = false,

		--[[ It tears. A heavy slow ball is the most literally destructive thing
		     in the roster at contact range, and the dismemberment is most of why
		     a player takes the shot at the front of a queue rather than the back
		     of it. ]]
		gibPower = 1.4,
		dismemberPower = 1.5,
		--[[ The hardest shove in the game, and the tactical point of the weapon
		     on this map: a corridor you cannot back out of becomes a corridor
		     with four studs of space in it. ]]
		knockback = 26,

		--[[ Never on a shelf, never on a pad, never in the shop. It is behind
		     four breaker boxes thrown in an order that did not exist ten minutes
		     ago, and every round the team wants one they read the maze again. ]]
		placeable = false,
		floorOnly = true,
		price = 0,
	},

	--[[
		── THE NOSTALGIC PUMP ───────────────────────────────────────────────────
		Crossroads' loot-room special, the fourth weapon you can only find, and
		the only one of the four that is a joke the player is in on.

		The flamethrower, the Tesla Rifle and the flintlock are all exotic — a
		cone, a chain, a hand cannon. This is the shotgun anybody who played
		Roblox in 2008 can already hear, sitting behind an objective on the map
		that is made of the same nostalgia, and the design brief for it is
		basically "make it feel like that".

		── WHICH MEANS THE WIDEST SPREAD IN THE GAME ───────────────────────────
		Fourteen pellets, more than anything else in the roster, at seven damage
		each and a hip spread of nine degrees. Point blank that is a wall — just
		under a hundred into one body, two Commons at once if they are stacked in
		a doorway. At twenty studs it is a scattering of chip damage,
		and that gap IS the weapon: it does not reward aim, it rewards letting
		them come.

		── AND IT IS SLOW, WHICH IS THE OTHER HALF ─────────────────────────────
		Seventy-five rounds a minute is a real pump between shots, against the
		DAO-12's hundred and sixty-five. Nothing else in this game makes you wait
		that long after committing to a shot, and a wall of pellets you could
		send twice a second would just be the DAO-12 with better numbers. The
		pause is what stops it being that.

		Twenty shells and no reserve, the same bargain the other three strike: an
		ammo crate tops up to reserveMax and nothing else does, so a zero there is
		what makes a found weapon genuinely finite.
	]]
	[Enums.Weapon.NostalgicPump] = {
		id = Enums.Weapon.NostalgicPump,
		displayName = "Nostalgic Pump",
		modelName = "NostalgicPump",
		-- Its biggest part is at the muzzle, so that end was taken for the stock.
		modelRotation = Vector3.new(0, 180, 0),
		slot = Enums.Slot.Primary,
		--[[ Shotgun rather than Special, unlike the other three loot weapons. The
		     class picks the viewmodel pose and this is a shoulder-fired long gun
		     with a barrel, not a tank on a strap. It is kept out of the shop by
		     floorOnly, which is a separate question from how it is held. ]]
		class = "Shotgun",
		--[[ Pump: it is one, and Pump is what racks it on the shooter's own
		     screen and plays the rack. "Single" behaved as Semi, so teammates
		     saw a pump the shooter never did. ]]
		fireMode = "Pump",

		--[[ Seven a pellet, as the DAO-12, and six more pellets to put it
		     with, which is the whole trade: everything lands at contact range
		     and almost nothing lands past twenty studs. ]]
		damage = 7,
		pellets = 14,
		rpm = 75,
		--[[ Twenty shells and nowhere to get a twenty-first. ]]
		magSize = 20,
		reserveMax = 0,
		--[[ The shotgun family's two, unchanged. This weapon's identity is the
		     cone and the pause; giving it more penetration than the guns it sits
		     beside would make it strictly better than them as well as different,
		     which is exactly what a found weapon must not be. ]]
		penetration = 2,
		penetrationFalloff = 0.7,

		--[[ Falls off harder and stops sooner than any other shotgun. The DAO-12
		     reaches three hundred studs at fifteen percent; this keeps almost
		     nothing past sixty and is finished at a hundred and twenty. It is a
		     doorway weapon and the numbers should say so before the player has
		     to find out. ]]
		falloffStart = 16,
		falloffEnd = 60,
		falloffMin = 0.12,
		maxRange = 120,

		--[[ The widest hip spread in the game, and aiming barely tightens it. A
		     pump shotgun that could be aimed into a slug would be a sniper with
		     fourteen bullets; what aiming buys here is the difference between
		     hitting a doorway and hitting a corridor. ]]
		spreadHip = 9.0,
		spreadAim = 6.4,
		spreadMoving = 10.5,
		spreadMax = 12.0,
		--[[ Bloom is almost irrelevant at 75rpm — there is nearly a second to
		     settle between shots — so it is set high and recovers fast, which
		     only ever punishes somebody trying to click through the pump. ]]
		bloomPerShot = 1.0,
		bloomRecovery = 5.5,

		--[[ A heavy single kick with time to come back down, the same shape the
		     flintlock has and for the same reason: no burst to control means the
		     recoil can be what the weapon deserves rather than what a burst can
		     survive. ]]
		recoilVertical = 3.0,
		recoilHorizontal = 0.5,
		recoilRecovery = 8.0,
		-- Below the pose's distance from the eye; see the FlintLock.
		kickback = 0.7,

		--[[ Never runs, since there is no reserve to reload from, but it is a
		     real number rather than a zero so a future round handing one out with
		     spare shells does not inherit an instant reload nobody chose. ]]
		reloadTime = 3.4,
		reloadPerShell = 0,
		drawTime = 1.0,
		aimTime = 0.4,

		walkSpeedScale = 0.94,
		aimWalkSpeedScale = 0.62,
		aimFov = 65,

		shakeMagnitude = 0.6,
		shakeRoughness = 8,
		tracerWidth = 0.1,
		tracerColor = Color3.fromRGB(255, 226, 176),
		muzzleFlashSize = 2.0,
		shellEject = true,

		--[[ It tears, at contact range, harder than either shop shotgun. Fourteen
		     pellets arriving together is the most literally destructive thing in
		     the roster inside ten studs, and the gore is most of why a player
		     lets a Common get close enough to use it properly. ]]
		gibPower = 0.9,
		dismemberPower = 0.9,
		knockback = 34,

		--[[ Never on a shelf, never on a pad, never in the shop. It is behind
		     four fires that will not stay lit, and every round the team wants one
		     they run the crossroads again. ]]
		placeable = false,
		floorOnly = true,
		price = 0,
	},

	--[[
		── BRICKBATTLER'S PACK ──────────────────────────────────────────────────
		Four of the seven classic tools, translated rather than transplanted.

		Their own numbers are brickbattle numbers — 5, 8, 25 — measured against a
		hundred-health PLAYER. A Common here has fifty health and `damage` reads
		directly as a shots-to-kill count, so porting them literally would make
		the paintball gun a ten-shot kill and the sword a joke. What is preserved
		is the RELATIONSHIP between them: the paintball sprays and barely stings,
		the slingshot is one flat precise shot, the sword is fast and close, the
		rocket removes a doorway.

		── DELIBERATELY SIDEGRADES ──────────────────────────────────────────────
		Every one of these is payable-for in Robux, which makes their power a
		fairness question rather than a taste one. So each sits BESIDE something
		already in the roster rather than above it: the paintball gun trades the
		MP7A1's damage for rate, the slingshot trades the Magnum's punch for a
		flat trajectory and no recoil, the sword trades the Machete's reach for
		speed, and the rocket is a smaller RPG-7 that does not delete a Tank.

		A hundred Robux buys VARIETY. It does not buy past the Dollars economy,
		and it must not: the RPG-7 costs ten won rounds and would be worth
		nothing the day a cheaper one could be bought with money.

		placeable = false on all four, for the reason the RPG-7 gives — a Director
		that leaves a paid weapon on a shelf has not made it cheaper, it has made
		the price meaningless.
	]]

	--[[ Fast, short and light. Less damage per swing than the Machete at nearly
	     half again its rate, and it gives up four studs of the Machete's reach
	     and two of its three bodies per arc to get there: this is a duel weapon
	     for a corridor, not a crowd-clearer, and the Lead Pipe on the shelf for
	     Dollars hits harder than it does. ]]
	[Enums.Weapon.ClassicSword] = {
		id = Enums.Weapon.ClassicSword,
		displayName = "Classic Sword",
		modelName = "ClassicSword",
		-- Point first, and rolled flat so the crossguard shows: it was seen edge-on.
		iconRotation = Vector3.new(0, 180, 90),
		-- Its own Tool, its own scripts, its own sounds. See nativeTool.
		nativeTool = true,
		slot = Enums.Slot.Melee,
		class = "Melee",
		fireMode = "Melee",
		passOnly = true,
		placeable = false,

		--[[ The classic's 30-against-10, and its reach. See LungeProfile for the
		     timing, which is the part that could not be ported literally. ]]
		--[[
			── THE LUNGE WAS NOT A MOVE, IT WAS WHAT THE SWORD DID ──────────────
			The original is one line: `if Tick - LastAttack < 0.2 then Lunge()`.
			Two tenths of a second — a deliberate double click, and everything
			slower than that is an ordinary slash.

			This said 0.9, and MeleeService will not accept two swings closer
			together than rpm x FIRE_DELAY_LENIENCY, which at 140rpm is 0.364s.
			0.364 is inside 0.9, so a player simply holding the attack button
			lunged EVERY TIME. The lockout was the only thing rationing it: the
			sword was a lunge machine on a one-second cycle and the ordinary slash
			barely existed at all.

			0.2 on its own does not fix it — it is BELOW that 0.364s floor, so the
			lunge becomes unreachable instead. The window has to sit above the
			floor AND the ordinary rhythm has to be able to sit outside it, which
			is only arrangeable by moving the swing rate as well. See rpm below.

			0.30 leaves a window between 182ms and 300ms: a 118ms target. A
			deliberate desktop double-click is about 120ms and a thumb double-tap
			on glass is 200-300ms, so the move is available on a phone — which is
			exactly what it was not.

			Spam-clicking still lunges. That is not a bug left in; it is the
			classic, where clicking fast is how you lunge.
		]]
		lunge = {
			window = 0.30,
			--[[ 0.8, which is the 0.2 + 0.6 the original's grip animation took,
			     rather than the 1.2 this was guessing at. ]]
			cooldown = 0.8,
			--[[ Three, measured rather than chosen: the original is Slash 10,
			     Lunge 30. ]]
			damageMultiplier = 3.0,
			rangeMultiplier = 1.6, -- 12 studs becomes 19, past even the Machete
		},

		--[[
			Twice the swing rate at half the bite, and the two are one change
			rather than two.

			The classic sword is a fast-clicking weapon — that is the feel of it —
			and the rate is also the only lever that puts a reachable lunge window
			above MeleeService's floor. See `lunge` above: 280rpm drops that floor
			from 0.364s to 0.182s, which is what leaves 0.30 any room.

			52 rather than 105 so the ladder does not move: 52 x 280/60 is 243 a
			second against the 245 this did at 140rpm — the same weapon arriving
			in smaller pieces. It still one-shots a 50hp Common, which is the
			constraint the whole melee rebalance was checked against, and the
			lunge lands at 156.
		]]
		damage = 52,
		rpm = 280,
		pellets = 1,
		magSize = 0,
		reserveMax = 0,
		penetration = 1,
		penetrationFalloff = 0.85,

		falloffStart = 9,
		falloffEnd = 12,
		falloffMin = 1.0,
		maxRange = 12,

		spreadHip = 0,
		spreadAim = 0,
		spreadMoving = 0,
		spreadMax = 0,
		bloomPerShot = 0,
		bloomRecovery = 0,

		recoilVertical = 0,
		recoilHorizontal = 0,
		recoilRecovery = 0,
		kickback = 0.22,

		reloadTime = 0,
		reloadPerShell = 0,
		drawTime = 0.22,
		aimTime = 0.1,

		walkSpeedScale = 1.1,
		aimWalkSpeedScale = 1.0,
		aimFov = 70,

		shakeMagnitude = 0.8,
		shakeRoughness = 6,
		tracerWidth = 0,
		tracerColor = WHITE_HOT,
		muzzleFlashSize = 0,
		shellEject = false,

		gibPower = 0.15,
		dismemberPower = 1.0,
		knockback = 18,
	},

	--[[ Sprays, and barely stings — the gun for somebody who would rather paint
	     than aim. What a ball takes off a body is its own Tool's business.

	     And it paints, which is the half it shipped without. See PaintProfile. ]]
	[Enums.Weapon.ClassicPaintballGun] = {
		id = Enums.Weapon.ClassicPaintballGun,
		displayName = "Classic Paintball Gun",
		modelName = "ClassicPaintballGun",
		-- Backwards and upside down: the hopper hung under it and the grip stood up.
		iconRotation = Vector3.new(180, 0, 0),
		-- Its mesh ran off three edges of its picture.
		iconFill = 0.6,
		-- Its own Tool, its own scripts, its own sounds. See nativeTool.
		nativeTool = true,
		slot = Enums.Slot.Primary,
		--[[
			── IT WAS AN SMG THAT HAPPENED TO BE GREEN ───────────────────────────
			"Auto" at a thousand rounds a minute, hitscan, thirteen a hit. It
			painted what it touched and it sounded right and it played like a
			Kriss Vector, because every number describing how it FIRES came off a
			submachine gun and only the ones describing how it LOOKS came off a
			paintball gun.

			The classic is one ball per click, and the ball is a thing in the
			world: it leaves the barrel, it crosses the room, and it arrives. You
			can watch it go, and you can miss a moving target by leading it wrong
			— which is not a mistake a hitscan weapon lets anybody make.

			So: Semi, three hundred a minute, which is about as fast as a hand
			clicks and is what the classic's rate limit really was. And a real
			travelling round; see `projectile` below.
		]]
		class = "Rifle",
		fireMode = "Semi",
		passOnly = true,
		placeable = false,

		--[[
			The ball itself.

			`gravity = false`, and that is the one deliberate departure from the
			original, which made an ordinary part and let it drop. A crosshair
			that does not compensate plus a ball that falls means every shot past
			about forty studs lands in the dirt and the player has no way to know
			by how much — the classic was aimed down a mouse cursor sitting on the
			target, which hides the whole problem. Straight flight is what makes a
			centre-screen crosshair tell the truth.

			Two hundred studs a second crosses a room in a fifth of a second and
			is still slow enough to watch leave the barrel. `color` is only the
			fallback: every real shot overrides it with that shot's paint, so the
			ball in the air, the splat it leaves and the streak the rest of the
			team sees are one colour.
		]]
		projectile = {
			speed = 200,
			lifetime = 3,
			size = Vector3.new(0.6, 0.6, 0.6),
			color = Color3.fromRGB(138, 201, 38),
			gravity = false,
			spin = 6,
		},

		--[[ Six, because the seventh is always a near-duplicate of one of the
		     first six at the size a splat is actually seen. Bright and saturated
		     on purpose: these land on grey concrete and brown crates, and a
		     muted palette would read as dirt rather than as paint. ]]
		paint = {
			colors = {
				Color3.fromRGB(255, 89, 94), -- red
				Color3.fromRGB(255, 202, 58), -- yellow
				Color3.fromRGB(138, 201, 38), -- green
				Color3.fromRGB(25, 130, 196), -- blue
				Color3.fromRGB(106, 76, 147), -- purple
				Color3.fromRGB(255, 122, 199), -- pink
			},
			maxMass = 240, -- the classic's 1.2 * 200
			budget = 600,
		},

		--[[
			What the screens say, and nothing else: its own Tool does the damage.
			Twenty-one a ball at three hundred a minute is 105 a second, against
			190 for a rifle. What it gave up in a fight is the spray, and a miss now
			costs a ball that has already left the barrel.
		]]
		damage = 21,
		rpm = 300,
		pellets = 1,
		--[[ Long, because the classic never reloaded at all. This is as close as a
		     game with magazines gets: about seven seconds of steady clicking
		     before the first one. ]]
		magSize = 36,
		reserveMax = 216,
		penetration = 1,
		penetrationFalloff = 0.6,

		--[[ ── INERT BELOW, AND LEFT HONEST ─────────────────────────────────
		     Falloff, spread and bloom describe a RAY, and this weapon no longer
		     casts one: BallisticsService hands a travelling round the aim vector
		     itself and ProjectileService resolves it flat, wherever it lands. The
		     classic fires dead straight and does the same damage at eighty studs
		     as at eight, which is exactly what the original did.

		     Kept rather than zeroed because audit.py requires a complete weapon,
		     and because a zero here would read to the next person as "no spread,
		     deliberately" rather than "not consulted". These are the numbers it
		     had; they are simply no longer asked. ]]
		falloffStart = 40,
		falloffEnd = 110,
		falloffMin = 0.45,
		maxRange = 220,

		spreadHip = 3.2,
		spreadAim = 1.5,
		spreadMoving = 1.6,
		spreadMax = 6.5,
		bloomPerShot = 0.22,
		bloomRecovery = 7,

		--[[ Recoil is NOT inert — it is a camera effect and the camera is still
		     here. Raised from a submachine gun's constant patter to one visible
		     nudge per click, which is what a weapon you fire deliberately should
		     feel like in the hands. ]]
		recoilVertical = 0.5,
		recoilHorizontal = 0.18,
		recoilRecovery = 9,
		kickback = 0.16,

		reloadTime = 2.2,
		reloadPerShell = 0,
		drawTime = 0.34,
		aimTime = 0.19,

		walkSpeedScale = 1.02,
		aimWalkSpeedScale = 0.85,
		aimFov = 62,

		shakeMagnitude = 0.35,
		shakeRoughness = 8,
		tracerWidth = 0.05,
		tracerColor = Color3.fromRGB(120, 220, 140),
		muzzleFlashSize = 0.6,
		shellEject = false,

		gibPower = 0.1,
		dismemberPower = 0.2,
		knockback = 4,
	},

	--[[
		One shot, no recoil at all, and it keeps going. Two body shots or one
		head, and then a long wait: the slowest-firing sidearm in the game by a
		distance.

		── WHAT MAKES IT PRECISE, WRITTEN HONESTLY ──────────────────────────────
		This used to say the pellet cancelled its own gravity, "which is the whole
		trick". The classic's does — the Tool's own Slingshot script hangs a
		BodyForce of mass × workspace.Gravity on it so it flies flat instead of
		arcing — and in THIS game that describes a mechanism which does not exist.
		Every weapon here is hitscan. Nothing drops, so nothing has any gravity to
		cancel, and a comment naming the trick that sets a weapon apart had named
		a trick every other weapon in the roster also has.

		What actually sets it apart is below and is real: falloff that barely
		starts before 150 studs and never takes more than a tenth, zero recoil,
		and no spread at all while aimed. It hits what it is pointed at, at any
		range a level contains. That is the same FEEL the classic's flat pellet
		gives, arrived at by the only means this game offers.
	]]
	[Enums.Weapon.ClassicSlingshot] = {
		id = Enums.Weapon.ClassicSlingshot,
		displayName = "Classic Slingshot",
		modelName = "ClassicSlingshot",
		-- It lay flat, fork away from the hand. Stood up and turned to face you.
		iconRotation = Vector3.new(90, 90, 0),
		-- Its own Tool, its own scripts, its own sounds. See nativeTool.
		nativeTool = true,
		slot = Enums.Slot.Secondary,
		class = "Pistol",
		fireMode = "Semi",
		passOnly = true,
		placeable = false,

		--[[
			── THE PELLET IS A THING IN THE WORLD, AND ALWAYS WAS ───────────────
			The last of the four still resolving at the trigger. Slingshot.lua
			makes a part, gives it a velocity and lets it go: PELLET_SPEED = 100,
			one stud cubed, BrickColor 26. A hitscan slingshot is a slingshot that
			does not sling anything.

			165 rather than the classic's 100, and that is the "optimised for the
			game" half written down. A hundred studs a second crosses a room in
			four tenths of a second, which is fine against a brickbattle opponent
			walking at sixteen and is not fine against a Common already running at
			you. 165 makes it a quarter of a second and is still visibly a pebble
			in flight rather than a line drawn instantly.

			`gravity = false` for the same reason the paintball's is: the original
			was aimed down a mouse cursor sitting on the target, which hides the
			drop entirely, and a centre-screen crosshair does not.

			The chain survives the change. `penetration` and `penetrationFalloff`
			below still mean what they meant — ProjectileService spends them over
			the flight instead of along a ray, so the pellet still punches a line
			of Commons for 32, 16 and 8.
		]]
		projectile = {
			speed = 165,
			--[[ The classic's two seconds. At 165 that is 330 studs, past this
			     weapon's own 300 of range, so it is a backstop rather than a
			     limit. ]]
			lifetime = 2,
			-- PELLET_SIZE, exactly.
			size = Vector3.new(1, 1, 1),
			-- BrickColor 26, "Black", which is what it has always been.
			color = Color3.fromRGB(27, 42, 53),
			gravity = false,
			--[[ A pebble tumbles, and faster than a rocket does: it is small and
			     has nothing keeping it pointed. ]]
			spin = 9,
		},

		--[[ Shoot the floor, go up. Tamer than the pack's because this weapon
		     fires at 75rpm rather than on a 0.12s cooldown — eight tenths of a
		     second between shots means you are already falling when the next one
		     lands, so the pack's compounding never gets going and the stack is a
		     bonus for a quick follow-up rather than a ladder to orbit.

		     That is the honest consequence of hanging it off a real weapon's
		     rate of fire, and it is the right shape for this game: a mobility
		     tool that clears a fence or reaches a rooftop, not flight. ]]
		pogo = {
			power = 90,
			stack = 25,
			maxStacks = 4,
			window = 2.0,
			maxUpSpeed = 160,
			directional = false,
			minDrop = 1.5,
			maxRange = 45,
		},

		damage = 32,
		rpm = 75,
		pellets = 1,
		magSize = 12,
		reserveMax = -1,
		--[[
			The classic's pellet does not stop at the first thing it touches. It
			carries on with HALF the bite, over and over, until it is under one
			point of damage and gives up — see PelletScript.lua, where the whole
			behaviour is `damage /= 2`.

			Three bodies and 0.5 is that rule in the terms this game already has.
			It is not a buff: the first body still takes 32, which is what it took
			before, and the change is only about what happens to whatever is
			standing behind it. A slingshot that punches down a line of Commons
			for 32, 16 and 8 is the classic; one that buries itself in the first
			one was a Magnum with a worse name.
		]]
		penetration = 3,
		penetrationFalloff = 0.5,

		--[[ No falloff worth the name, and this is the sidegrade: it trades the
		     Magnum's stopping power for a shot that lands exactly where it is
		     pointed, at any range a level contains. ]]
		falloffStart = 150,
		falloffEnd = 260,
		falloffMin = 0.9,
		maxRange = 300,

		spreadHip = 1.1,
		spreadAim = 0,
		spreadMoving = 0.9,
		spreadMax = 2.2,
		bloomPerShot = 0.1,
		bloomRecovery = 9,

		recoilVertical = 0,
		recoilHorizontal = 0,
		recoilRecovery = 14,
		kickback = 0.04,

		reloadTime = 1.6,
		reloadPerShell = 0,
		drawTime = 0.28,
		aimTime = 0.16,

		walkSpeedScale = 1.05,
		aimWalkSpeedScale = 0.9,
		aimFov = 55,

		shakeMagnitude = 0.2,
		shakeRoughness = 5,
		tracerWidth = 0.04,
		tracerColor = Color3.fromRGB(60, 60, 60),
		muzzleFlashSize = 0,
		shellEject = false,

		gibPower = 0.15,
		dismemberPower = 0.3,
		knockback = 6,
	},

	--[[ A smaller RPG-7, and smaller on purpose. That one costs ten won rounds
	     and deletes a Tank; this one clears a doorway and leaves the Tank angry.
	     Two rockets, no resupply beyond a crate's share, and a blast that will
	     take the user with it at close range — which is the classic rocket's own
	     oldest lesson and worth keeping. ]]
	[Enums.Weapon.ClassicRocketLauncher] = {
		id = Enums.Weapon.ClassicRocketLauncher,
		displayName = "Classic Rocket Launcher",
		modelName = "ClassicRocketLauncher",
		-- Its mesh ran off the left edge of its picture.
		iconFill = 0.85,
		-- Its own Tool, its own scripts, its own sounds. See nativeTool.
		nativeTool = true,
		slot = Enums.Slot.Secondary,
		class = "Launcher",
		fireMode = "Semi",
		passOnly = true,
		placeable = false,

		--[[
			── IT WAS A SHOTGUN THAT MADE AN EXPLOSION ───────────────────────────
			Hitscan, with blastRadius and blastDamage at the end of the ray. Pull
			the trigger and the far wall is already on fire. That is not what a
			classic rocket launcher is and it is not how anybody plays against
			one: the whole weapon is the second and a half between firing and
			landing, which is long enough for the target to move and long enough
			for the shooter to have been wrong.

			So it flies now. The reference implementation is in
			the launcher's own RocketScript — a servo that pushes the
			missile toward a point one stud further along its own nose every
			frame, at seven times the distance it has fallen behind.

			That servo settles at a measurable speed: the target advances one stud
			per frame and the body has to cover one stud per frame to keep up, so
			at sixty frames a second it cruises at about SIXTY STUDS A SECOND. That
			is the classic, and it is slow — slow enough to sidestep, which was the
			point of it.

			Seventy-five here rather than sixty, and that is the "optimised for the
			game" part written down: a brickbattle opponent walked at sixteen studs
			a second and a Charger in this game covers thirty. The extra fifteen is
			what keeps the weapon usable against the things it now has to hit, and
			it is still visibly a rocket you can watch cross a street.

			── AND NONE OF THIS BLOCK RUNS ANY MORE ────────────────────────────
			The servo itself was carried over here for a while — a `servo` field,
			the wind-up off a dead stop, all of it measured. It is gone, and so is
			the pellet's bounce beside it, because this weapon is `nativeTool`
			now: its own Tool's RocketScript fires it, BallisticsService returns
			before ever calling ProjectileService, and every number below was
			describing a round this game no longer spawns.

			The block is kept rather than deleted because it is still the honest
			description of what this weapon IS, and it is what the game would fly
			if nativeTool were ever dropped. Treat it as a specification, not as
			live tuning. See docs/BRICKBATTLE_WEAPONS.md.
		]]
		projectile = {
			speed = 75,
			--[[ The pack's own FLIGHT_TIME. At seventy-five studs a second that is
			     750 studs, which is twice this weapon's range and therefore a
			     backstop rather than a limit — it exists so a rocket fired at the
			     sky stops being an object eventually. ]]
			lifetime = 10,
			--[[ The classic template, exactly: Vector3.new(1, 1, 4), studs on every
			     face. See ServerLauncher.lua. ]]
			size = Vector3.new(1, 1, 4),
			-- BrickColor 23, "Bright blue", which is the colour it has always been.
			color = Color3.fromRGB(13, 105, 172),
			--[[ The classic sets AssemblyLinearVelocity every frame, which
			     overrides gravity in practice. False says the same thing once. ]]
			gravity = false,
			--[[ Barely. A rocket is nose-forward and a spinning one reads as
			     debris; enough to say "in flight" and not enough to look out of
			     control. Unused while this weapon runs its own Tool's scripts —
			     see nativeTool — and kept honest for the day it does not. ]]
			spin = 1.5,
		},

		blastRadius = 16,
		blastDamage = 170,

		--[[ Away from the blast, not up from the floor — shooting the wall
		     behind you is the move, and shooting your own feet costs you health
		     from your own explosion, which is the classic rocket jump's oldest
		     bargain and worth keeping intact.

		     No stacking: one rocket, one shove, and a reload long enough that
		     chaining is not on offer. ]]
		pogo = {
			power = 130,
			stack = 0,
			maxStacks = 1,
			window = 0,
			maxUpSpeed = 160,
			directional = true,
			minDrop = 0,
			maxRange = 30,
		},

		damage = 90,
		rpm = 30,
		pellets = 1,
		magSize = 1,
		reserveMax = 2,
		penetration = 1,
		penetrationFalloff = 1.0,

		falloffStart = 200,
		falloffEnd = 320,
		falloffMin = 1.0,
		maxRange = 360,

		spreadHip = 1.4,
		spreadAim = 0,
		spreadMoving = 1.2,
		spreadMax = 2.6,
		bloomPerShot = 0,
		bloomRecovery = 6,

		recoilVertical = 2.4,
		recoilHorizontal = 0.5,
		recoilRecovery = 5,
		kickback = 1.1,

		reloadTime = 3.4,
		reloadPerShell = 0,
		drawTime = 0.62,
		aimTime = 0.38,

		walkSpeedScale = 0.9,
		aimWalkSpeedScale = 0.68,
		aimFov = 60,

		shakeMagnitude = 3.4,
		shakeRoughness = 9,
		tracerWidth = 0.12,
		tracerColor = Color3.fromRGB(255, 170, 90),
		muzzleFlashSize = 2.4,
		shellEject = false,

		gibPower = 1.0,
		dismemberPower = 1.0,
		knockback = 70,
	},

	-- ── ONE GAME PASS EACH ──────────────────────────────────────────────────
	--[[
		The two below are sold for Robux and for nothing else, and a player who has neither of them has
		missed nothing in a fight. That is the promise, and it is measured: docs/WEAPON_BALANCE.md has both
		beside every gun that costs in-game money. Both stand between the middle and the upper third of
		those, the Fourth of July behind the RPG-7 it shares a slot with. Neither is the best at anything. What one pays for is how they look and how they shoot.

		Neither is in the game until its file is (Util/NewGuns), and then neither is its pass.
	]]

	--[[ The old lamplighter's pole, cut down to a gun. Every shot tosses one small flame. On a zombie it
	     burns three seconds (`lights`), which is a plain Common and nobody bigger, and on a wall it waits
	     eight for the next one: a doorway with three flames round it is shut for a while. `lights` is what
	     keeps it in its place: at first a flame burned until the zombie fell, armor or not, and no gun one
	     can earn brought down as many in a minute. Against one body it is slow, because fire is; a
	     Tank or a Witch does not catch fire from it at all (RequisitionConfig.IncendiarySkipsBosses,
	     the same as with the flare gun). ]]
	[Enums.Weapon.Lamplighter] = {
		id = Enums.Weapon.Lamplighter,
		displayName = "Lamplighter",
		modelName = "Lamplighter",
		slot = Enums.Slot.Primary,
		class = "Launcher",
		fireMode = "Auto",
		passOnly = true,
		placeable = false,

		-- What the flame does as it hits. The rest is the fire's (InfectedConfig.burnDamagePerSecond).
		damage = 14,
		rpm = 150,
		pellets = 1,
		magSize = 12,
		reserveMax = 72,
		penetration = 0,
		penetrationFalloff = 1,

		projectile = {
			speed = 110,
			lifetime = 6,
			size = Vector3.new(0.3, 0.3, 0.3),
			color = Color3.fromRGB(255, 170, 84),
			gravity = true,
			spin = 0,
		},
		flame = {
			kind = "lamp",
			weight = 0.5,
			burns = 8,
			reach = 2.5,
			catches = 3,
			lights = 3,
			most = 14,
		},
		ignites = true,

		falloffStart = 300,
		falloffEnd = 600,
		falloffMin = 1,
		maxRange = 400,

		spreadHip = 1.6,
		spreadAim = 0.3,
		spreadMoving = 0.8,
		spreadMax = 3,
		bloomPerShot = 0.15,
		bloomRecovery = 6,

		recoilVertical = 0.5,
		recoilHorizontal = 0.15,
		recoilRecovery = 9,
		kickback = 0.12,

		reloadTime = 2.6,
		reloadPerShell = 0,
		drawTime = 0.6,
		aimTime = 0.26,

		walkSpeedScale = 0.95,
		aimWalkSpeedScale = 0.66,
		aimFov = 60,
		-- A puff of gas. Half of what a pistol is to the horde, by itself and not from a suppressor.
		quiet = 0.5,

		shakeMagnitude = 0.3,
		shakeRoughness = 7,
		tracerWidth = 0,
		tracerColor = Color3.fromRGB(255, 170, 84),
		muzzleFlashSize = 0.55,
		shellEject = false,

		gibPower = 0,
		dismemberPower = 0,
		knockback = 6,
	},

	--[[ A firework, made on a porch and fired from the hip. The rocket is slower than the launchers' and its
	     blast not half of theirs, over a third of the width: it clears a doorway and no street, and a Tank
	     gets a scratch. Shot at the sky it goes off by itself. Its burst is another one every time
	     (`firework`), and reaches farther to the eye than it hurts.
	     A wide blast is what carries off a horde that walks: with fifteen studs and fourteen rockets it
	     brought down twice as many in a minute as the best gun one can earn (docs/WEAPON_BALANCE.md). ]]
	[Enums.Weapon.FourthOfJuly] = {
		id = Enums.Weapon.FourthOfJuly,
		displayName = "Fourth of July",
		modelName = "Fourth of July",
		slot = Enums.Slot.Secondary,
		class = "Launcher",
		fireMode = "Semi",
		passOnly = true,
		placeable = false,

		-- As with every round that flies, the blast is all of it. See ProjectileProfile.
		damage = 0,
		blastRadius = 9,
		blastDamage = 180,
		rivalBlast = 70,

		projectile = {
			speed = 150,
			-- Two hundred studs, and then it bursts where it is.
			lifetime = 1.3,
			size = Vector3.new(0.4, 0.4, 1.6),
			color = Color3.fromRGB(196, 40, 34),
			gravity = false,
			spin = 0,
		},
		firework = 5,

		rpm = 40,
		pellets = 1,
		magSize = 1,
		reserveMax = 7,
		penetration = 1,
		penetrationFalloff = 1,

		falloffStart = 400,
		falloffEnd = 400,
		falloffMin = 1,
		maxRange = 400,

		spreadHip = 1.6,
		spreadAim = 0.3,
		spreadMoving = 1.4,
		spreadMax = 3,
		bloomPerShot = 0,
		bloomRecovery = 6,

		recoilVertical = 3.2,
		recoilHorizontal = 0.8,
		recoilRecovery = 6,
		kickback = 0.55,

		reloadTime = 1.9,
		reloadPerShell = 0,
		drawTime = 0.6,
		aimTime = 0.3,

		walkSpeedScale = 0.96,
		aimWalkSpeedScale = 0.66,
		aimFov = 62,

		shakeMagnitude = 1.6,
		shakeRoughness = 10,
		tracerWidth = 0,
		tracerColor = Color3.fromRGB(255, 120, 80),
		muzzleFlashSize = 1.5,
		shellEject = false,

		gibPower = 0,
		dismemberPower = 0,
		knockback = 40,
	},
} :: { [string]: WeaponDefinition }

--[[
	Whether a swing this soon after the last one is a lunge.

	The ONE place the rule lives, called by both sides on their own clock. See
	LungeProfile for why that is safe and why the numbers are spaced the way they
	are. `since` is seconds since this player's previous swing, and a first swing
	— nothing to follow — passes a delta big enough to fail, which it must: a
	lunge is a follow-up by definition.
]]
function WeaponConfig.isLunge(definition: WeaponDefinition, since: number): boolean
	local profile = definition.lunge
	if not profile or typeof(since) ~= "number" or since ~= since then
		return false
	end
	return since > 0 and since <= profile.window
end

--[[
	Which colour this shot is painted in, or nil for a gun that paints nothing.

	── DERIVED FROM THE SEED, AND THAT IS THE WHOLE REASON IT LIVES HERE ────────
	The shot seed is the one number client and server already agree on — see
	ShotPattern, which builds the pellet cone out of it for exactly this reason.
	Taking the colour from it means the tracer the shooter draws locally, the
	tracer everybody else receives, and the splat the server puts on the wall are
	all the same colour without a single extra byte on the wire or a round trip
	to find out.

	Rolling it freely on the server instead would have given a green tracer
	followed by a pink splat, which reads as two different things happening.

	Not an anti-cheat surface: a client picking seeds until it gets the colour it
	likes has cheated its way to a colour.
]]
function WeaponConfig.paintColor(definition: WeaponDefinition, seed: number): Color3?
	local profile = definition.paint
	if not profile then
		return nil
	end
	local count = #profile.colors
	if count == 0 or typeof(seed) ~= "number" or seed ~= seed then
		return nil
	end
	return profile.colors[math.floor(math.abs(seed)) % count + 1]
end

--[[
	Seconds between shots. Derived rather than stored so that editing `rpm` is
	always sufficient and the two can never disagree.
]]
function WeaponConfig.getFireDelay(definition: WeaponDefinition): number
	return 60 / math.max(definition.rpm, 1)
end

--[[
	Damage multiplier at a given distance, following the falloff curve described
	in the header. Clamped, so a shot past falloffEnd still does falloffMin rather
	than dropping to zero and feeling broken.
]]
function WeaponConfig.getFalloffMultiplier(definition: WeaponDefinition, distance: number): number
	if distance <= definition.falloffStart then
		return 1
	end
	if distance >= definition.falloffEnd then
		return definition.falloffMin
	end
	local span = definition.falloffEnd - definition.falloffStart
	local alpha = (distance - definition.falloffStart) / math.max(span, 1e-3)
	return 1 + (definition.falloffMin - 1) * alpha
end

--[[
	Looks up a weapon by id, returning nil for an unknown id rather than
	erroring — callers receive ids over the network and must handle garbage.

	A gun whose file has not been imported (Util/NewGuns) is unknown in just that way, and to the
	four below as well.
]]
function WeaponConfig.get(weaponId: string): WeaponDefinition?
	return if NewGuns.isIn(weaponId) then WeaponConfig.Definitions[weaponId] else nil
end

--[[ The same for a gun that is not in the game just now: for what looks for its file, and for a
     save that must not lose it. Nothing that lists, sells, gives or draws a gun asks this. ]]
function WeaponConfig.known(weaponId: string): WeaponDefinition?
	return WeaponConfig.Definitions[weaponId]
end

--[[
	Whether a downed survivor may fire this. Any pistol, and nothing else.

	One rule for the three places that need it, because they disagreed. The
	inventory kept whatever pistol the survivor carried (a Magnum, a Glock, the
	Berettas) and the server's fire gate allowed only the M1911A1, so going down
	with any other sidearm disarmed you completely: every shot silently dropped.
	InventoryService.setIncapacitated stashes anything this refuses and hands
	over GameConfig.Survivor.IncapWeapon; BallisticsService and WeaponController
	gate on it.

	A native Tool is refused even when its class says Pistol: its own script
	fires it, not BallisticsService, so nothing here could hold it to the rule.
]]
function WeaponConfig.firesWhileDowned(definition: WeaponDefinition?): boolean
	return definition ~= nil
		and definition.class == "Pistol"
		and definition.fireMode ~= "Melee"
		and (definition :: any).nativeTool ~= true
end

local inGame: { [string]: WeaponDefinition } = {}
local inGameAt = -1

--[[ Every definition of a weapon that is in the game, keyed by weapon id. Safe to iterate. ]]
function WeaponConfig.all(): { [string]: WeaponDefinition }
	if inGameAt ~= NewGuns.version() then
		inGameAt = NewGuns.version()
		inGame = {}
		for id, definition in WeaponConfig.Definitions do
			if NewGuns.isIn(id) then
				inGame[id] = definition
			end
		end
	end
	return inGame
end

--[[ Every weapon id that lives in the given inventory slot. ]]
function WeaponConfig.idsForSlot(slot: string): { string }
	local ids = {}
	for id, definition in WeaponConfig.all() do
		if definition.slot == slot then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

--[[ Every weapon id in a class, e.g. every SMG. Used by item placement so the
     map offers a spread of weapon types rather than four rifles in a row. ]]
function WeaponConfig.idsForClass(class: WeaponClass): { string }
	local ids = {}
	for id, definition in WeaponConfig.all() do
		if definition.class == class then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

return WeaponConfig
