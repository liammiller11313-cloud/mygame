--!nonstrict
--[[
	ViewmodelController — the gun the player actually looks at.

	Almost everything a shooter's weapons "feel" like lives in this file. The
	damage numbers are in WeaponConfig, the hits are on the server, and the
	player experiences neither. What they experience is a shape in the lower
	right of the screen that leans when they turn, settles when they stop, drops
	into the sights when they aim, and snaps when they fire.

	── SPRINGS, NOT TWEENS ─────────────────────────────────────────────────────
	Read Shared/Util/Spring.lua's header. Every motion below is a spring because
	a shot fired mid-recovery has to ADD to what is already moving. A tween would
	have to cancel and restart, and the restart is visible: the weapon stalls for
	a frame on exactly the shots where the player most needs it to feel
	continuous. Springs just accumulate.

	Impulses are scaled by `speed * e` so the config numbers mean what they say.
	A critically damped spring kicked with velocity v0 peaks at v0/(w*e), so
	feeding it `kickback * w * e` makes the weapon travel exactly `kickback`
	studs at the top of the kick. WeaponConfig's units stay honest.

	── WHERE THE MODEL COMES FROM ──────────────────────────────────────────────
	ReplicatedStorage.Assets.Viewmodels, cloned. The lookup key is WeaponConfig's
	`modelName` FIRST, because that is the literal name of the artist's model and
	the only key guaranteed to match it: the PPSh ships as "(71 Mag) PPSh-41",
	which is neither our enum key nor its display name. Weapon id, display name
	and a whitespace-insensitive sweep follow, so a folder populated by
	PlaceholderFactory's grey-boxes still resolves.

	Whatever is found is treated as somebody else's model rather than as ours:
	scripts are stripped before it can run any, every part is anchored and made
	unqueryable, a Muzzle is invented at the front of its bounding box if the art
	did not ship one, and a model whose scale is wildly wrong for its class is
	fitted to it — a six-stud rifle a stud and a half from the eye is a wall, not
	a weapon.

	If nothing matches, a blocky stand-in is built here instead. That is not a
	nicety: a client that boots before the asset folder replicates must still
	have a weapon in frame, and a player holding nothing has no idea whether the
	game is broken or they are out of ammo.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	One render-step binding, running after the camera so it poses against the
	final camera CFrame. Every part is anchored and the whole model moves with a
	single Model:PivotTo, which is one engine-side call regardless of part count.
	Shells come from a fixed ring of parts that is never grown and never
	destroyed, so a firefight allocates nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local AmmoConfig = require(Shared.Config.AmmoConfig)
local GameConfig = require(Shared.Config.GameConfig)
local ModelFacing = require(Shared.Util.ModelFacing)
local GunMotion = require(script.Parent.GunMotion)
local ViewmodelArms = require(script.Parent.ViewmodelArms)
local MuzzleFlash = require(script.Parent.Parent.Effects.MuzzleFlash)
local Registry = require(Shared.Util.Registry)
local Device = require(Shared.Util.Device)
local Spring = require(Shared.Util.Spring)
local Trove = require(Shared.Util.Trove)

local PA = Attributes.Player
local STATE = Enums.SurvivorState

-- After the camera, so the weapon is posed against the CFrame that will
-- actually be rendered this frame — including recoil, shake and hit-stop.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 3
local RENDER_NAME = "FL_Viewmodel"

export type Pose = {
	hip: Vector3,
	aim: Vector3,
	tilt: number,
	length: number,
	-- How far aiming pushes it out at the most, with a sight on it that is looked through. See Guns/Held.
	most: number?,
}

--[[
	Where the weapon sits relative to the camera, in studs (right, up, forward),
	and how long a weapon of that class is assumed to be at that distance.

	None of this lives in a Config: WeaponConfig owns what a gun DOES, and the
	pose is a property of the viewmodel art, not of the balance. Anything a
	designer would retune lives there; anything an artist would retune is here.

	Keyed by `definition.class`, NOT by weapon id. A pose describes how a weapon
	is held rather than which one it is — every rifle in the roster sits in the
	same place — so six entries cover all sixteen guns, and the seventeenth
	inherits a correct pose on the day someone adds it instead of silently
	falling through to a generic one. Per-weapon exceptions go in WEAPON_POSE.

	`aim` puts the weapon on the screen's centre line. When a model carries a
	"Sight" or "AimPoint" attachment, that point is put there instead, and all this
	still says is how far from the eye.

	`length` is what the offsets assume the gun measures along its longest axis.
	It is what the grey-box is built to and what a supplied model is fitted to,
	so a real model and a placeholder frame identically.
]]
local DEFAULT_POSE: Pose = {
	hip = Vector3.new(0.85, -0.75, -1.55),
	aim = Vector3.new(0, -0.32, -1.05),
	tilt = math.rad(-3), -- a dead-square weapon reads as a screenshot, not a gun
	length = 1.8,
}

local CLASS_POSE: { [string]: Pose } = {
	Pistol = {
		hip = Vector3.new(0.7, -0.62, -1.2),
		aim = Vector3.new(0, -0.26, -0.85),
		tilt = math.rad(-4),
		length = 0.95,
	},
	SMG = {
		hip = Vector3.new(0.8, -0.7, -1.4),
		aim = Vector3.new(0, -0.3, -1.0),
		tilt = math.rad(-3),
		length = 1.55,
	},
	Rifle = {
		hip = Vector3.new(0.85, -0.75, -1.6),
		aim = Vector3.new(0, -0.3, -1.1),
		tilt = math.rad(-3),
		length = 1.9,
	},
	-- The glass has to sit dead on the centre line or the pull-in reads as a
	-- misalignment rather than as magnification.
	Marksman = {
		hip = Vector3.new(0.88, -0.78, -1.75),
		aim = Vector3.new(0, -0.22, -0.7),
		tilt = math.rad(-2),
		length = 2.15,
	},
	Shotgun = {
		hip = Vector3.new(0.9, -0.8, -1.7),
		aim = Vector3.new(0, -0.34, -1.2),
		tilt = math.rad(-2),
		length = 2.0,
	},
	--[[ Longer and heavier than a rifle, and held lower to say so. A belt-fed gun
	     is carried rather than shouldered — dropping the hip pose and pulling it
	     further out is what reads as weight before the player has fired it. ]]
	LMG = {
		hip = Vector3.new(0.92, -0.86, -1.85),
		aim = Vector3.new(0, -0.34, -1.15),
		tilt = math.rad(-3),
		length = 2.3,
	},
	--[[ On the shoulder, not in front of the chest. Well right of centre and
	     tilted hard, because the tube has to clear the head — a launcher posed
	     like a rifle puts its own body through the camera. ]]
	Launcher = {
		hip = Vector3.new(1.05, -0.55, -1.7),
		aim = Vector3.new(0.42, -0.3, -1.1),
		tilt = math.rad(-8),
		length = 2.6,
	},
	--[[ Held like an LMG and carried lower, because the tank is the heavy part
	     and it sits on the shoulder rather than in front of the eye. Short in
	     `length`: what pokes forward is a nozzle, not a barrel, so the generic
	     long-gun pose would push it a foot too far into the world. ]]
	Special = {
		hip = Vector3.new(0.86, -0.8, -1.45),
		aim = Vector3.new(0, -0.36, -1.05),
		tilt = math.rad(-5),
		length = 1.35,
	},
	--[[
		Melee, and the numbers are measured rather than felt.

		A pose's offset only means something as an ANGLE from the lens, because
		the camera is 70 degrees vertical: an x of 0.95 at z = -1.3 is a much
		wider angle than the same x at z = -1.85. Written out, every gun sits at
		about 29 degrees horizontal and 25 vertical, in a tight band —

		    Pistol 30.3/27.3 · SMG 29.7/26.6 · Rifle 28.0/25.1
		    Marksman 26.7/24.0 · Shotgun 27.9/25.2 · LMG 26.4/24.9
		    Launcher 31.7/17.9 · Special 30.7/28.9

		— and melee was at 36.2 horizontal and 34.7 VERTICAL. The vertical half of
		the frame is 35 degrees, so the pivot was sitting three tenths of a degree
		from the bottom edge with the whole blade hanging below it. Not "hard to
		see": off screen, and further off on a phone, where the horizontal half
		drops from 51 to 43 degrees.

		So this is the guns' own average, worked back into offsets at z = -1.35:
		x = 1.35·tan(29°) = 0.75, y = -1.35·tan(26°) = -0.66. A melee weapon is
		now framed exactly where a gun is, which is what was asked for.

		The tilt comes back with it. -14 degrees was nearly twice the steepest
		gun's, and it was tipping the blade further out of a frame it was already
		leaving.
	]]
	Melee = {
		hip = Vector3.new(0.75, -0.66, -1.35),
		--[[ Melee never aims, but the value is still blended toward whenever
		     something else pulls the pose in — so it sits slightly inboard of the
		     hip, the way every gun's does, rather than somewhere the weapon would
		     lurch to. ]]
		aim = Vector3.new(0.62, -0.55, -1.25),
		tilt = math.rad(-8),
		length = 1.6,
	},
}

--[[ Exceptions, keyed by weapon id, for the guns whose class pose is wrong for
     them specifically. Kept as short as possible: an entry written out here by
     hand is a promise to retune it every time the class pose moves. The melee
     family is added to this same table below, but GENERATED from one length
     each, which is how five weapons avoid being five of those promises. ]]
local WEAPON_POSE: { [string]: Pose } = {
	-- A six-inch revolver is a hand longer than the 1911 and hangs heavier, so
	-- it sits further out and further down than the rest of its class.
	[Enums.Weapon.Magnum357] = {
		hip = Vector3.new(0.72, -0.66, -1.32),
		aim = Vector3.new(0, -0.27, -0.92),
		tilt = math.rad(-4),
		length = 1.15,
	},
	--[[ The Lamplighter goes to a shoulder, and it is long: its lantern would hang right under what is being shot
	     at. So it is held a little lower and further to the side than a tube, and level, and the place is what
	     Guns/Held makes of it. Aimed, the ring on top of the lantern is the sight. ]]
	[Enums.Weapon.Lamplighter] = {
		hip = Vector3.new(1.02, -0.72, -1.6),
		aim = Vector3.new(0, -0.24, -0.72),
		tilt = math.rad(-3),
		length = 2.4,
	},
	--[[ The Fourth of July is held like a tube that is short enough for a hip. The star on top of it is its
	     sight, and it comes up in front of the eye for that. ]]
	[Enums.Weapon.FourthOfJuly] = {
		hip = Vector3.new(0.92, -0.66, -1.62),
		aim = Vector3.new(0, -0.3, -1.05),
		tilt = math.rad(-5),
		length = 2,
	},
	--[[
		The flintlock is in the Special class with the flamethrower and the Tesla
		Rifle, and it is not carried like either of them.

		That class pose is a fuel tank on a shoulder: well right of centre, held
		low, tilted hard, because what pokes forward is a nozzle. A flintlock is
		pointed — the whole weapon is one long barrel and an eye behind it — so
		it comes up towards the centre line and levels off, which is also what
		makes the four degrees of recoil read as a barrel jumping rather than as
		a tank shifting.

		`length` deliberately matches the class exactly. It is not a hold, it is
		a SCALE: a supplied model whose longest axis is more than 1.45x away from
		it gets resized to fit, so changing this number changes the size of
		somebody's model rather than where it sits. Leaving it alone means this
		override cannot make the gun bigger or smaller than the class already
		would — it only moves it. If the barrel looks stubby in the hand, this
		one field is the thing to raise.
	]]
	[Enums.Weapon.FlintLock] = {
		hip = Vector3.new(0.76, -0.66, -1.35),
		aim = Vector3.new(0, -0.28, -0.95),
		tilt = math.rad(-4),
		length = 1.35,
	},
	--[[ A shotgun by class, and there is no stock on it to put to a shoulder: it is
	     held out like a big pistol. At the class's distance a gun this short sits at
	     the bottom of the picture behind its own two hands, so it comes nearer and up. ]]
	[Enums.Weapon.SawnOff] = {
		hip = Vector3.new(0.8, -0.68, -1.45),
		aim = Vector3.new(0, -0.3, -1.05),
		tilt = math.rad(-3),
		length = 1.95,
	},
}

--[[
	How long each melee weapon actually is, in studs.

	One class pose cannot serve these five, and the reason is `length` — which is
	not decoration. It is what a SUPPLIED model is scaled to (see fitScale) and
	what the grey-box is built to. With every melee weapon sharing the class's
	1.6, a combat knife was fitted to the size of a machete and drawn as a slab
	most of a metre long filling the bottom of the screen. That is the shape in
	the report: not a pose problem, a units problem.

	A bat is genuinely twice a knife, so the numbers are measured rather than
	felt: a machete is about a forearm and a half, a fire axe and a bat are
	two-handed tools most of a body-height long, a lead pipe sits between.
]]
local MELEE_LENGTH: { [string]: number } = {
	[Enums.Weapon.Knife] = 0.9,
	[Enums.Weapon.Machete] = 1.6,
	[Enums.Weapon.LeadPipe] = 1.5,
	[Enums.Weapon.FireAxe] = 2.0,
	[Enums.Weapon.BaseballBat] = 2.1,
}

--[[
	A melee pose for a weapon of that length, built rather than hand-written.

	The angular argument in CLASS_POSE.Melee above is the whole point and it must
	survive: every weapon in this game sits about 29 degrees off the centre line
	horizontally and 26 vertically, and melee reads as a gun does because it obeys
	that. So the ANGLES are fixed here and only the distance moves — a longer
	weapon is pushed further from the eye, exactly as the LMG and the Marksman are
	pushed past the rifle, and its offsets are then recomputed to hold the same
	angle at the new distance.

	Which means adding a sixth melee weapon is one number in the table above, and
	moving the class pose is not a promise to retune five entries by hand.
]]
local MELEE_TAN_X = 0.554 -- tan(29°)
local MELEE_TAN_Y = 0.488 -- tan(26°)
--[[ Distance from the eye: a fixed near offset plus a share of the weapon's own
     length. Fitted to the two poses that were already tuned by hand — the rifle
     at 1.9/-1.6 and the LMG at 2.3/-1.85 — so the melee family lands in the same
     band as the guns rather than in one of its own. ]]
local MELEE_NEAR = 0.55
local MELEE_REACH = 0.55
--[[ Melee never aims, but the value is still blended toward whenever something
     else pulls the pose in, so it sits slightly inboard of the hip the way every
     gun's does. These are CLASS_POSE.Melee's own hip:aim ratios. ]]
local MELEE_AIM_LATERAL = 0.83
local MELEE_AIM_DEPTH = 0.93

local function meleePose(length: number): Pose
	local z = -(MELEE_NEAR + MELEE_REACH * length)
	local hip = Vector3.new(-z * MELEE_TAN_X, z * MELEE_TAN_Y, z)
	return {
		hip = hip,
		aim = Vector3.new(hip.X * MELEE_AIM_LATERAL, hip.Y * MELEE_AIM_LATERAL, hip.Z * MELEE_AIM_DEPTH),
		tilt = CLASS_POSE.Melee.tilt,
		length = length,
	}
end

for weaponId, length in MELEE_LENGTH do
	WEAPON_POSE[weaponId] = meleePose(length)
end

--[[ The pose for a weapon: its own if it has earned one, otherwise its class's.
     The class lookup is the one that must always resolve, so an unknown or
     missing class falls through to the generic long-gun pose rather than nil. ]]
local function poseFor(weaponId: string?, definition: any): Pose
	local override = if weaponId then WEAPON_POSE[weaponId] else nil
	if override then
		return override
	end
	local class = definition and definition.class
	return (class and CLASS_POSE[class]) or DEFAULT_POSE
end

--[[
	The field of view the offsets above were authored against — Roblox's default,
	and what the camera sits at from the hip until the player changes it (FIELD OF
	VIEW). See hipDepth for any other.

	Apparent size goes as 1/tan(fov/2), so a scope that pulls the frame from 70
	degrees to the M1A EBR's 34 magnifies the weapon 2.3x. Left uncompensated the
	gun swallows the screen at exactly the moment the player is trying to see
	past it, so the pose is pushed out by the same factor and the weapon keeps
	the size it has from the hip. Read off the live camera rather than off
	definition.aimFov so it tracks the aim ramp and the sprint widen for free.
]]
local POSE_FOV = 70
local POSE_FOV_TAN = math.tan(math.rad(POSE_FOV) * 0.5)
--[[ How much of a chosen view the hip pose answers, by standing nearer or further off.
     With none of it (0) a pistol is nearly a third smaller at 90 than at 60, and
     further in from its corner. With all of it (1) the hand would stand still on the
     screen and the gun, that much nearer the eye, would come out two fifths longer. At
     this much a pistol's outline keeps its size to a twentieth, and any other weapon's
     to about an eighth. ]]
local VIEW_SHARE = 0.7
-- The narrowest gun in the roster, the M1A EBR at 34 degrees, asks for 2.3x.
local MAX_FOV_COMPENSATION = 3

--[[ How far a supplied model's longest axis may be from its class `length`
     before it is scaled to fit. Artists' guns arrive at wildly different
     scales; a band this wide leaves anything plausible alone and only rescues
     the ones that would otherwise fill the frame or vanish into it. ]]
local FIT_TOLERANCE = 1.45

--[[ A "Sight" further from the model's pivot than this is not a sight, it is a
     mis-named attachment on somebody's free model, and honouring it would throw
     the weapon off screen the moment the player aims. ]]
local SIGHT_MAX_OFFSET = 2.5

--[[ Shared with the world model, so both hands agree about what an artist
     called the end of the barrel. ]]
local MUZZLE_NAMES = ModelFacing.MuzzleNames
local SIGHT_NAMES = { "Sight", "AimPoint", "AimPart", "Iron" }

-- Sway. The weapon lags the camera, which is the single cheapest cue that the
-- thing has mass. Clamped so a flick of the mouse cannot throw it off screen.
local SWAY_SPEED = 11
local SWAY_DAMPING = 0.85
local SWAY_POSITION_GAIN = 1.5
local SWAY_ROTATION_GAIN = 2.6
local SWAY_MAX = 0.14
local SWAY_AIM_SCALE = 0.25 -- down the sights the weapon is braced, not carried

-- Bob. Frequency is per stud travelled rather than per second, so it stays in
-- step with the legs whatever the survivor's speed multiplier is doing.
local BOB_FREQUENCY = 0.75
local BOB_HORIZONTAL = 0.055
local BOB_VERTICAL = 0.04
local BOB_ROLL = math.rad(0.9)
--[[ Down the sights next to nothing: a gun held to the eye goes along with the head. At 0.3 the front
     sight walked half a degree to either side of what was shot at with every step. ]]
local BOB_AIM_SCALE = 0.06
local BOB_SMOOTHING = 8

-- Kick. speed/damping are the spring's; the magnitude comes from the weapon.
local KICK_SPEED = 19
local KICK_DAMPING = 0.62
local KICK_ROTATION_SPEED = 17
local KICK_ROTATION_DAMPING = 0.55
-- Peak displacement of a critically damped spring kicked with velocity v0 is
-- v0/(w*e). Pre-multiplying by w*e makes the config number the actual peak.
local IMPULSE_GAIN = math.exp(1)
--[[
	Degrees of muzzle rise per stud of kickback. Pure feel; the camera's real
	recoil is CameraController's and comes from WeaponConfig.

	── 11, DOWN FROM 26 ───────────────────────────────────────────────────────
	At 26 this was the reason the game felt like it aimed at the sky, and it was
	not the recoil system — the CAMERA only moves 1 to 3 degrees on a shot and
	about 4 under sustained fire, which is modest. It was the gun in your hands.

	Simulated against the spring below (speed 17, damping 0.55, and the same
	IMPULSE_GAIN pre-multiply), a single shot pitched the VIEWMODEL:

	    RPG-7      24.9 deg        Magnum .357   17.1 deg
	    Shotgun    22.1 deg        M24           16.0 deg
	    M1A EBR    17.8 deg        AKM           15.1 deg held

	Twenty-five degrees is the barrel leaving the top of the frame. The comment
	on KICK_AIM_SCALE below already flagged the shape of this — thirteen degrees
	across a 34-degree aimed frame, "the sights leave the screen entirely between
	shots" — and treated it as an aiming problem, which meant the same number was
	still doing it from the hip where nobody had measured it.

	11 puts the same weapons at 10.5, 9.3, 7.5, 7.2, 6.8 and 6.4. The heavy guns
	still throw the muzzle further than the light ones, in the same order and by
	the same ratios, because this scales all of them — nothing about the roster's
	relative feel moved. What went is the part where the gun pointed upward far
	enough to become the thing you were looking at.
]]
local KICK_PITCH_PER_STUD = 11
--[[ Down the sights the weapon is shouldered, and the M1A EBR's 0.5-stud kick
     would otherwise throw thirteen degrees of pitch across a 34-degree frame —
     the sights leave the screen entirely between shots. Braced, the same shot
     still reads, because the camera's own recoil is doing the shouting. ]]
local KICK_AIM_SCALE = 0.5

local FLASH_SECONDS = 0.035 -- roughly two frames; any longer reads as a flare

--[[ Particles per shot at a muzzleFlashSize of 1, scaled by the weapon's own.
     Small numbers on purpose: at 1100rpm even eight sparks a shot is 150 live
     particles, and the point is a suggestion of burning powder rather than a
     firework. ]]
local MUZZLE_SPARKS = 8
local MUZZLE_SMOKE = 2

--[[
	Muzzle particles are the most expensive pixels the client draws, and not
	because there are many of them: they are a foot from the near plane, so a
	handful of soft alpha quads covers a large fraction of the screen and every
	one of them is overdraw. On a phone, at a Vector's eleven hundred rounds a
	minute, that is the fill-rate spike arriving on exactly the frames the player
	is trying to aim.

	Smoke takes the deeper cut of the two. Sparks are small, bright and brief and
	are what actually reads as a shot; smoke is the large soft one and is nearly
	all of the overdraw.

	Floors of 3 and 1 stay below, so a shot on a phone still flashes — the
	existing math.max is what keeps this from ever silencing a gun.

	The floor of 1 is a puff a shot, though, and at eleven hundred rounds a minute
	that is eighteen a second whatever the device. So smoke is rationed by the clock
	as well: a puff every MUZZLE_SMOKE_EVERY seconds at the most, and the smaller
	the device the longer it waits. A slow gun never notices.
]]
local MUZZLE_SMOKE_EVERY = 0.12
local muzzleSparkScale = 1
local muzzleSmokeScale = 1

local function adoptMuzzleScale()
	muzzleSparkScale = Device.pick({ Mobile = 0.55, Tablet = 0.75 }, 1)
	muzzleSmokeScale = Device.pick({ Mobile = 0.3, Tablet = 0.6 }, 1)
end
local FLASH_LIGHT_RANGE = 14
local FLASH_LIGHT_BRIGHTNESS = 5

--[[ Sized for the fastest gun in the roster, not for a comfortable average: the
     Vector cycles at 1100rpm, so a ten-shell ring is recycling brass that is
     still in the air and a burst looks like it ejected three cases. ]]

-- Placeholder geometry only. Real weapons come from Assets/Viewmodels; these
-- colours exist so a missing model reads as "no art yet" rather than as a bug.
local BLOCK_COLOR = Color3.fromRGB(46, 44, 42)
local BLOCK_ACCENT = Color3.fromRGB(28, 27, 26)
local BLADE_COLOR = Color3.fromRGB(168, 170, 176)

--[[ States in which the weapon is not in the player's hands. A downed survivor
     is firing a pistol from the floor and a pinned one has both arms occupied;
     in neither case does a viewmodel in the corner of the screen tell the truth
     about what is happening to them. ]]
local HIDDEN_STATES: { [string]: boolean } = {
	[STATE.Incapacitated] = true,
	[STATE.Pinned] = true,
	-- Both hands are on the ledge: a gun in front of the camera is wrong.
	[STATE.LedgeHanging] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
}

local ViewmodelController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local model: Model? = nil
local muzzle: Attachment? = nil

--[[
	── A PAIR, IN FIRST PERSON ─────────────────────────────────────────────────

	PlaceholderFactory splits a dual-wield into two named halves with a Handle,
	a Grip and a Muzzle each; this is the half of it the player actually looks
	at. Three things follow from there being two guns:

	  * They are POSED HERE, not where the artist left them. A pair is modelled
	    side by side because that is how you build one, and side by side a stud
	    apart is not what akimbo looks like down a camera. The two halves are
	    pushed out, forward and canted, against the offsets below.
	  * Two arms, and neither of them is the support hand. The ordinary pistol
	    path builds a right arm and returns early precisely because a lone hand
	    hovering beside a pistol looks wrong; here the left hand has its own gun
	    to hold.
	  * The muzzle ALTERNATES. One flash, moved to whichever gun just fired,
	    because that is the whole read of a dual-wield: the guns take turns.

	One table rather than five loose locals, for two reasons. This file is near
	Luau's 200-per-scope ceiling and every top-level name spends some of it; and
	both muzzles are resolved ONCE at build time here rather than being searched
	for per shot, which at the pair's 620rpm was a full GetDescendants walk on
	the frame the player is least able to spare one.

	`muzzle` still points at whichever gun last fired, so every existing reader —
	the tracer origin, the flash, getMuzzle — keeps working unchanged for
	every weapon that is not a pair.
]]
local dual = {
	left = nil :: Model?,
	right = nil :: Model?,
	muzzleLeft = nil :: Attachment?,
	muzzleRight = nil :: Attachment?,
	--[[ Which gun fires the NEXT shot. Starts false so the first round of a
	     magazine comes out of the right hand, which is the one the player's eye
	     is already on. ]]
	nextIsLeft = false,
	--[[
		How far right the pair has to move for its MIDDLE to sit where a single
		gun's would. Zero for everything that is not a pair.

		poseDualHalves leaves the right gun on the pivot and the left one across
		from it, so the pair's visual centre is half its own spread to the LEFT
		of where the pose table thinks the weapon is. From the hip that is fine —
		the gun is off to one side anyway. Aiming is not: the pistol pose pulls x
		to zero to put the weapon on the centre line, which for a pair centres
		the RIGHT gun and drags the left one straight across the crosshair.

		Measured rather than typed, because the spread is a multiple of the
		model's own width and no constant here could be right for two different
		pairs.
	]]
	centreShift = 0,
}
--[[ The round in the hand during a reload, and when it goes. Declared up here
     with the rest of the model's own state rather than beside the magazine
     below, because destroyModel has to be able to drop the reference — the
     round is parented INSIDE the viewmodel, so a weapon swap has already
     destroyed it and only the stale pointer is left. Declared later, those two
     assignments were silently creating globals. ]]
local roundContainer: Instance? = nil
local roundExpiry = 0

--[[ The gun's MuzzleFlash, with what this file hangs on it: `light`, `sparks`,
     `smoke`, and `smokeAt`, when the next puff is due. ]]
local flash: any = nil
local flashUntil = 0

local swayPosition = Spring.new(Vector3.zero, SWAY_SPEED, SWAY_DAMPING)
local swayRotation = Spring.new(Vector3.zero, SWAY_SPEED, SWAY_DAMPING)
local kickPosition = Spring.new(Vector3.zero, KICK_SPEED, KICK_DAMPING)
local kickRotation = Spring.new(Vector3.zero, KICK_ROTATION_SPEED, KICK_ROTATION_DAMPING)

local current = {
	weaponId = nil :: string?,
	definition = nil :: any,
	--[[ What is on it from the workbench, as the line of its build and its name, and the look that
	     makes of it. See setWeapon. ]]
	text = nil :: string?,
	tag = "",
	look = "",
	pose = DEFAULT_POSE :: Pose,
	--[[ The model's sight, in pivot space, or nil for a model that did not ship
	     one. Down the sights the pose is solved so that THIS point lands on the
	     centre line, which is what makes a scoped model's glass line up with the
	     crosshair instead of merely near it. ]]
	sightOffset = nil :: Vector3?,
	--[[ The least share of its hip distance it may be held at. See leastDepth. ]]
	leastDepth = 0,
	aiming = false,
	aimAlpha = 0,
	bobPhase = 0,
	bobAmount = 0,
	lastYaw = 0,
	lastPitch = 0,
	hidden = false,
	reloadRoll = 0, -- eased target for the reload lean, 0 or 1
	reloading = false,
	--[[ Seconds into the inspect, or -1 when it is not running. See INSPECT_*. ]]
	inspectClock = -1,
	--[[ Which way the next melee stroke travels. See onMeleeSwing. ]]
	swingSign = 1,
	--[[ How many a gun that keeps its cases until it opens has fired since it did. ]]
	spent = 0,
	--[[ A bomb out of the hand: the arm that threw it and since when, and the mount the
	     server still has it in, which is out of the picture until the server lets go of it,
	     or until thrownUntil if it never does. See onThrow. ]]
	throwArm = nil :: Model?,
	throwAt = 0,
	thrownMount = nil :: Instance?,
	thrownUntil = 0,
	--[[ The camera the gun was last posed for, how far from there the eye was in the end, and since
	     when that has been going on. See watchEye. ]]
	posedCamera = nil :: Camera?,
	posedAt = CFrame.identity,
	eye = Vector3.zero,
	eyeSince = -1,
	eyeSaid = false,
}

--[[
	The inspect: the gun turned over in your hands so you can actually look at it.

	Everything about the viewmodel until now was REACTIVE — sway answers the
	mouse, bob answers your feet, kick answers the trigger — so the weapon was
	only ever seen from the one angle it is held at, moving because something
	happened to it. This is the one motion the player asks for.

	Blended on top of the same pose everything else composes into rather than
	replacing it, so a shove or a step still reads through the inspect and the
	gun never goes rigid.

	── IT MUST NEVER COST YOU A FIGHT ──────────────────────────────────────────
	Cancelled the instant anything real happens: aiming, firing, reloading, a
	swing, a shove, a weapon swap, or the model being hidden. A player who is
	admiring their rifle when a Hunter comes round the corner has to be shooting
	on the next frame, not on the frame after the animation finished. That rule is
	why this is an offset and not a takeover — cancelling is just letting the
	alpha fall, and the fall is already the return half of the motion.
]]
local INSPECT_SECONDS = 2.1
--[[ Fractions of the motion spent coming up and going back. The remainder is the
     hold, which is the part the player is actually looking at. ]]
local INSPECT_IN = 0.22
local INSPECT_OUT = 0.26
--[[ Where it goes. Z is toward the camera — the pose table's hip Z is negative,
     which is away — so this brings the weapon closer as well as up, and inboard
     toward the centre line where there is room to turn it. ]]
local INSPECT_OFFSET = Vector3.new(-0.22, 0.30, 0.38)
--[[ And which way it turns. Yaw swings the muzzle across so the receiver's flank
     faces the camera, roll lays it over, pitch lifts the barrel. ]]
local INSPECT_PITCH = math.rad(12)
local INSPECT_YAW = math.rad(48)
local INSPECT_ROLL = math.rad(-22)
--[[ A slow extra turn across the hold, so the weapon is still moving while it is
     being looked at. A pose that arrives and freezes reads as a stuck frame. ]]
local INSPECT_TURN = math.rad(16)

--[[
	The reload, which the viewmodel has never shown.

	`reloadRoll` has been declared in `current` since the file was written, with
	the comment "eased target for the reload lean", and nothing has ever read it.
	So everyone else watches you reload — CarryVisualService animates the
	third-person model — and the one person who cannot see it is you. In a
	first-person shooter the reload is the second most-performed animation there
	is, and this one was a number counting down behind a gun that did not move.

	── ROLLED, NOT PULLED IN ───────────────────────────────────────────────────
	The obvious version drags the weapon toward the chest, and it is wrong: those
	2.6 seconds are the most vulnerable in the game, and taking away the middle of
	the screen while a Hunter is closing is punishing the player for a mechanic
	they did not choose to be in. Rolling the weapon about its own long axis turns
	the receiver toward the camera — which is what selling a reload actually
	needs — while leaving the view down the barrel clear.

	Scaled by (1 - aimAlpha) as well: the aim pose is solved around the model's
	own sight so the glass lands on the crosshair, and rolling it while aiming
	would peel the sight off the centre line.
]]
local RELOAD_SECONDS = 0.16 -- how fast the lean eases in and out
local RELOAD_ROLL = math.rad(34)
local RELOAD_PITCH = math.rad(-11)
local RELOAD_DROP = Vector3.new(0.04, -0.10, 0.06)

--[[ And a slide. The gun goes over on its side and in toward the middle, the way it
     does when the arm behind it is all that holds somebody up, and stays where it can
     be fired from: the barrel keeps its line. Down the sights it does none of this, for
     the reason the reload does not. The view leans too (CameraController), and the two
     go by one number. ]]
local SLIDE_ROLL = math.rad(15)
local SLIDE_OFFSET = Vector3.new(-0.07, 0.05, 0.05)

--[[ Ease in and out of a 0..1 ramp. The motion is a trapezoid and every corner
     of it goes through here, so nothing in the inspect starts or stops abruptly. ]]
local function smoothstep(alpha: number): number
	local a = math.clamp(alpha, 0, 1)
	return a * a * (3 - 2 * a)
end

local cameraController: any = nil

-- ── model construction ──────────────────────────────────────────────────────

--[[
	Makes somebody else's model safe to hold.

	The supplied guns are real models with real baggage: a LocalScript in one
	would run the moment the clone is parented to the Camera, and a Sound left
	Playing would loop under the player's ear forever with nothing to stop it.
	Both are stripped here, while the clone is still parented to nil.

	What goes is what the server takes out of the copies it prepares
	(PlaceholderFactory's STRIPPED_CLASSES), with anything inside it. The copy
	here can be the artist's own, and the two have to measure the same gun.
]]
local function prepare(instance: Instance)
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			--[[ Anchored, unqueryable and shadowless. A viewmodel lives under the
			     Camera where there is no physics anyway, but leaving CanQuery on
			     would let the player's own shots raycast into their gun. ]]
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.CastShadow = false
			descendant.Massless = true
		elseif descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		elseif descendant:IsA("Sound") then
			-- Every sound this weapon makes is played by WeaponController, in 2D,
			-- on the frame it happened. Nothing the model brought is wanted.
			descendant:Destroy()
		elseif
			descendant:IsA("ProximityPrompt")
			or descendant:IsA("ClickDetector")
			or descendant:IsA("BodyMover")
		then
			-- A prompt would show: its words, over the gun in the player's own hands.
			descendant:Destroy()
		elseif descendant:IsA("Camera") then
			--[[ A ThumbnailCamera, left behind by whoever rendered the model's
			     marketplace icon. It is in more supplied models than not, and a
			     viewmodel is parented to Workspace.CurrentCamera — so this is a
			     Camera nested inside the live one, and it is inside every
			     bounding box the fit and the muzzle are measured from. ]]
			descendant:Destroy()
		end
	end
end

local function block(parent: Instance, name: string, size: Vector3, offset: CFrame, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	--[[
		SurfaceType, not NormalId, and getting that wrong was not cosmetic.

		These two properties take Enum.SurfaceType — Smooth, Studs, Inlet. They
		were being handed Enum.NormalId.Front, which is a FACE, and Roblox rejects
		a wrong-typed property assignment by THROWING. So this function raised on
		its first part, every time, and took buildFallback down with it: the model
		was abandoned half-built and setWeapon never finished.

		Which is why melee was invisible in first person. Not the pose, and not
		the art — the stand-in threw before it had a second part, and any weapon
		with no supplied viewmodel drew nothing at all. Every other file in this
		project already wrote Enum.SurfaceType.Smooth here; this one did not.
	]]
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

--[[
	The stand-in. Deliberately crude and deliberately correct in silhouette: a
	pistol is short, a rifle is long, a shotgun is fat, a machete is a blade.
	The player must be able to tell what they are holding from the shape alone,
	because that is all a placeholder can promise.
]]
local function buildFallback(weaponId: string, definition: any, pose: Pose): Model
	local built = Instance.new("Model")
	built.Name = weaponId

	-- Built to the pose's own length, so a stand-in frames exactly where the
	-- real model will and swapping the art in is not also a retune.
	local length = pose.length

	if definition and definition.fireMode == "Melee" then
		local grip =
			block(built, "Handle", Vector3.new(0.16, 0.16, 0.25 * length), CFrame.new(), BLOCK_ACCENT)
		--[[ Every dimension off `length`, including the blade's depth. It used to
		     be a flat 0.42 studs tall whatever the weapon was, which is a machete's
		     blade drawn on a combat knife. ]]
		block(
			built,
			"Blade",
			Vector3.new(0.06, 0.26 * length, 0.75 * length),
			CFrame.new(0, 0.075 * length, -0.5 * length) * CFrame.Angles(math.rad(6), 0, 0),
			BLADE_COLOR
		)
		built.PrimaryPart = grip
		return built
	end

	--[[ Girth is the weapon's own: a sidearm is thin everywhere, and ten pellets
	     leave a barrel wide enough to see. Both read off the definition so the
	     silhouette still says something true about what is being held. ]]
	local girth = (if definition and definition.slot == Enums.Slot.Secondary then 0.74 else 1.0)
		* (if definition and definition.pellets > 1 then 1.3 else 1.0)

	local receiver = block(
		built,
		"Handle",
		Vector3.new(0.2 * girth, 0.34 * girth, 0.5 * length),
		CFrame.new(0, 0, 0.05 * length),
		BLOCK_COLOR
	)
	block(
		built,
		"Barrel",
		Vector3.new(0.12 * girth, 0.12 * girth, 0.55 * length),
		CFrame.new(0, 0.06 * girth, -0.45 * length),
		BLOCK_ACCENT
	)
	block(
		built,
		"Grip",
		Vector3.new(0.16 * girth, 0.46 * girth, 0.22 * girth),
		CFrame.new(0, -0.36 * girth, 0.2 * length) * CFrame.Angles(math.rad(12), 0, 0),
		BLOCK_ACCENT
	)
	if definition and definition.magSize > 0 then
		-- Clamped hard at the top: the PPSh's seventy-one rounds would otherwise
		-- hang a magazine down past the bottom of the screen.
		local depth = math.clamp(definition.magSize / 50, 0.35, 1) * 0.5
		block(
			built,
			"Magazine",
			Vector3.new(0.14 * girth, depth, 0.2 * girth),
			CFrame.new(0, -0.2 * girth - depth * 0.5, -0.05 * length),
			BLOCK_ACCENT
		)
	end

	built.PrimaryPart = receiver
	return built
end

--[[ A name reduced to the part a human would call the same: "AK-12", "AK 12"
     and "ak_12" all collapse onto one key. ]]
local function normalise(name: string): string
	local stripped = string.gsub(name, "[%s%-_%.]", "")
	return string.lower(stripped)
end

--[[ A candidate template: the model itself, or one out of a folder of variants,
     since OrganizeAssets lays some categories out that way. ]]
local function asModel(entry: Instance?): Model?
	if not entry then
		return nil
	end
	if entry:IsA("Model") then
		return entry
	end
	if entry:IsA("Folder") then
		return entry:FindFirstChildOfClass("Model")
	end
	return nil
end

--[[
	The model for a weapon, out of ReplicatedStorage.Assets.

	`modelName` is tried FIRST and that ordering is the entire reason the field
	exists: the artist's PPSh is called "(71 Mag) PPSh-41", which matches neither
	the enum key `PPSh41` nor the display name "PPSh-41", and every earlier
	lookup order silently handed that weapon a grey box. Weapon id and display
	name follow for the grey-boxes PlaceholderFactory names after the enum, then
	a whitespace- and case-insensitive sweep as a last resort for "AK 12" vs
	"AK-12" and friends.

	── AND THEN WEAPONS, IF VIEWMODELS HAS NOTHING ─────────────────────────────
	Viewmodels first, always: an entry there is somebody deliberately authoring a
	separate first-person model and it must win. But somebody who has built a
	machete has built ONE machete, and the server already knows that — it falls
	back to the world model when preparing a viewmodel for exactly this reason.

	This is the same fallback on the reading side, and it exists because the two
	halves could disagree. If anything at all stops the prepared viewmodel from
	reaching Assets.Viewmodels — a name collision under park, a client that
	resolved a weapon before the folder replicated — the user's own model is
	sitting one folder over, already on this machine, and drawing a grey box
	instead of using it is a worse answer than any argument for purity.

	Safe because nothing here trusts what it finds: the clone is stripped of
	scripts, anchored, made unqueryable and fitted to the pose regardless of which
	folder it came out of. A world model is a prop; that is all either folder ever
	holds.
]]
local function findIn(folder: Instance, keys: { string }): Model?
	for _, key in keys do
		local found = asModel(folder:FindFirstChild(key))
		if found then
			return found
		end
	end

	local wanted = {}
	for _, key in keys do
		wanted[normalise(key)] = true
	end
	for _, child in folder:GetChildren() do
		if wanted[normalise(child.Name)] then
			local found = asModel(child)
			if found then
				return found
			end
		end
	end
	return nil
end

local function findTemplate(weaponId: string, definition: any): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil
	end

	local keys = table.create(3)
	if definition and definition.modelName then
		table.insert(keys, definition.modelName)
	end
	table.insert(keys, weaponId)
	if definition and definition.displayName then
		table.insert(keys, definition.displayName)
	end

	for _, name in { "Viewmodels", "Weapons" } do
		local folder = assets:FindFirstChild(name)
		if folder then
			local found = findIn(folder, keys)
			if found then
				return found
			end
		end
	end
	return nil
end

local function largestPart(instance: Instance): BasePart?
	local best: BasePart? = nil
	local bestVolume = -1
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			local size = descendant.Size
			local volume = size.X * size.Y * size.Z
			if volume > bestVolume then
				best = descendant
				bestVolume = volume
			end
		end
	end
	return best
end

--[[ First attachment matching any of `names`, ranked by the order given rather
     than by tree order, in one descendant walk. A supplied model can carry
     dozens of parts and walking it once per candidate name is wasteful on a
     weapon swap that already has a clone to pay for. ]]
local function findAttachment(root: Instance, names: { string }): Attachment?
	local best: Attachment? = nil
	local bestRank = math.huge
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Attachment") then
			local rank = table.find(names, descendant.Name)
			if rank and rank < bestRank then
				best = descendant
				bestRank = rank
			end
		end
	end
	return best
end

--[[ Something to hang attachments off. Prefers the artist's own PrimaryPart,
     then a "Handle" (what a Tool-derived model calls its grip), then the
     biggest thing present. Deliberately never PROMOTED to PrimaryPart: a part
     whose own rotation is arbitrary would drag the whole weapon's orientation
     with it the first time the model is pivoted. ]]
local function attachmentHost(built: Model): BasePart?
	local primary = built.PrimaryPart
	if primary then
		return primary
	end
	local handle = built:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		return handle
	end
	return largestPart(built)
end

--[[
	Puts the weapon's pivot where the pose table expects it: front down the
	barrel, top up.

	── NOTHING IS WORKED OUT HERE ──────────────────────────────────────────────
	Which way the gun points and which side is up is ModelFacing's answer, turned
	by WeaponConfig.modelRotation, and it is the one the server builds every
	teammate's Grip from. The copy in front of the camera can be either of two
	things: the artist's own model, when there is one in Assets.Viewmodels, or
	the server's prepared copy, which carries that Grip. The two are read by one
	rule, so which of them a gun happens to have cannot turn it.

	This function used to measure the first kind for itself, by a rule that agreed
	with the server's about the barrel and not about the top. Reported from a
	real game: right on a teammate, on its side in your own hands.

	── AND IT NEVER JUMPS ──────────────────────────────────────────────────────
	The pose table puts this point at the hip and on the centre line, so where it
	sits in the gun decides where the gun sits on screen. It is the same place for
	every gun of a kind, whichever way its model was built: the hold point if it
	has one, else its PrimaryPart, else the middle of its box. Turning a gun
	round, or over, turns it about that point and moves nothing else.

	WorldPivot is only honoured with no PrimaryPart, so that goes. Its place in
	the gun is kept, one line up.
]]
local function pinPivot(built: Model, definition: any, supplied: boolean)
	-- The turn is about the artist's model. The stand-in this file builds when
	-- there is none is already the right way round.
	local rotation = if supplied and definition then definition.modelRotation else nil
	--[[ A pair is posed by its first gun, which in the server's copy is the right
	     one: the half every other path in the game treats as the weapon. ]]
	local pair = if definition and definition.dualWield then ModelFacing.halvesOf(built) else nil
	local reading = if pair
		then ModelFacing.read(pair[1].model, rotation, pair[1].handle)
		else ModelFacing.read(built, rotation, nil, supplied and ModelFacing.isMelee(definition))
	if not reading then
		return
	end

	local frame = reading.frame
	local primary = built.PrimaryPart
	if primary and not reading.hold then
		frame = CFrame.new(primary:GetPivot().Position) * frame.Rotation
	end
	built.PrimaryPart = nil
	built.WorldPivot = frame
end

--[[
	Scales a supplied model to the length its class pose was authored for.

	Guns arrive at every scale imaginable: the same rifle exported at Roblox's
	scale, at another engine's, or at whatever the mesh happened to be. Anything
	within FIT_TOLERANCE is left exactly as the artist made it; only the models
	that would otherwise fill the frame or vanish inside it are touched. Measured
	on the longest axis, because which way a model points is the one thing about
	it we genuinely cannot know.
]]
local function fitScale(built: Model, pose: Pose)
	-- (Without what was put on it at the workbench, or a pistol would shrink for its suppressor.)
	local _, size = ModelFacing.ownBox(built)
	local longest = math.max(size.X, size.Y, size.Z)
	if longest < 1e-3 then
		return
	end
	local ratio = longest / pose.length
	if ratio <= FIT_TOLERANCE and ratio >= 1 / FIT_TOLERANCE then
		return
	end
	-- ScaleTo rejects a handful of exotic instance trees; a model at the wrong
	-- scale is survivable, an error that kills the swap is not.
	local ok = pcall(function()
		built:ScaleTo(built:GetScale() * (pose.length / longest))
	end)
	if not ok then
		warn(string.format("[ViewmodelController] could not scale %q to fit", built.Name))
	end
end

-- ── arms ────────────────────────────────────────────────────────────────────
--[[ Cloned from the player's own avatar, in Weapon/ViewmodelArms — every
     function there takes what it needs as an argument, which is what let it
     move out of this file. What a given weapon DOES with them is below: a
     pistol or a blade gets one hand, a pair gets two grips, everything else gets
     a grip and a forestock. ]]

--[[
	How a pair is arranged in front of the camera. One table, like `dual` below,
	because this file is near Luau's per-scope local ceiling and three constants
	that are only ever read together do not need three names.

	Spread is HALF the distance between the two guns, in multiples of ONE gun's
	own width — see poseDualHalves for why not the pair's. It was 1.5, which was
	arithmetic rather than observation and came out wrong on screen: the right
	gun sits right of centre because that is where a single pistol's viewmodel is
	tuned to sit, so 1.5 widths of separation left the LEFT gun on the centre
	line instead of mirroring it. 3.0 puts the pair either side of the crosshair.

	Forward is in multiples of one gun's length, and Cant is the outward yaw that
	makes the pair read as held rather than floating.
]]
local DUAL = table.freeze({
	Spread = 3.0,
	Forward = 0.10,
	Cant = math.rad(7),
})

--[[
	Places both arms on a built weapon.

	The support hand is skipped for a pistol: a one-handed grip with a second hand
	floating under the barrel looks far worse than no second hand, and the whole
	point of a sidearm silhouette is that it is held in one.
]]
--[[ The Muzzle attachment inside one half of a pair. Each half is a whole gun
     that went through the weapon pipeline, so it has one; nil means the half is
     missing rather than that the art forgot. ]]
local function findMuzzleIn(half: Model?): Attachment?
	if not half then
		return nil
	end
	for _, descendant in half:GetDescendants() do
		if descendant:IsA("Attachment") and descendant.Name == "Muzzle" then
			return descendant
		end
	end
	return nil
end

--[[
	Spreads a pair into an akimbo pose and remembers the two halves.

	The artist's arrangement is deliberately discarded. A pair is modelled side
	by side, touching, because that is how you duplicate a gun — and down a
	camera that reads as one wide gun rather than as two. Each half is pivoted
	to its own side of the model origin, pushed forward, and canted outward.

	Returns false when the model is not a pair or is missing a half, in which
	case everything downstream takes the ordinary single-weapon path.
]]
local function poseDualHalves(built: Model): boolean
	if built:GetAttribute("FL_DualWield") ~= true then
		return false
	end
	local left = built:FindFirstChild("FL_Left")
	local right = built:FindFirstChild("FL_Right")
	if not (left and left:IsA("Model") and right and right:IsA("Model")) then
		return false
	end

	--[[ Measured off ONE gun, not off the pair. The pair's box spans both halves
	     AND the gap the artist left between them, so basing the spread on it
	     feeds the current spacing back into the new spacing — a model built with
	     the two guns far apart would be pushed further apart still, and one built
	     with them touching would barely move. One pistol's own width is a fixed
	     thing to reason from. ]]
	local ok, _, size = pcall(ModelFacing.ownBox, right)
	local spread = if ok and size then math.max(size.X, 0.25) * DUAL.Spread else DUAL.Spread
	local forward = if ok and size then math.max(size.Z, 0.4) * DUAL.Forward else DUAL.Forward

	--[[
		THE RIGHT GUN DOES NOT MOVE SIDEWAYS, AND THAT IS DELIBERATE.

		Placing the two halves symmetrically about the pivot is the obvious thing
		and it is wrong here, because the pivot IS the right gun: adoptDualWeapon
		makes its Handle the model's PrimaryPart, so GetPivot follows it and
		moving it moves the frame everything else is measured in. A symmetric
		placement therefore slides the whole pair off the pose the camera code
		was tuned against.

		So the right gun stays exactly where a single pistol's viewmodel already
		sits — a position that is already tuned and already looks right — and the
		left gun is placed across from it. The pair then straddles the centre
		line without any of the pose table being re-derived, and the read is
		honest: your pistol, and another one in the other hand.
	]]
	local origin = built:GetPivot()
	right:PivotTo(origin * CFrame.new(0, 0, -forward) * CFrame.Angles(0, -DUAL.Cant, 0))
	left:PivotTo(origin * CFrame.new(-spread * 2, 0, -forward) * CFrame.Angles(0, DUAL.Cant, 0))

	dual.left = left :: Model
	dual.right = right :: Model
	dual.nextIsLeft = false
	-- The right gun sits on the pivot and the left `spread * 2` to its left, so
	-- the pair's middle is `spread` to the left of it. See dual.centreShift.
	dual.centreShift = spread
	return true
end

--[[
	How near the lens a wide FIELD OF VIEW may bring this weapon, as a share of its
	hip distance.

	Roblox draws nothing nearer than the camera's near plane, a tenth to half a stud
	by device, so a gun held nearer than this would have its back cut open in the
	corner of the picture. One that is under the picture there, or a launcher right
	of it, has nothing to lose. Measured for the widest picture there is (90 degrees
	and a sprint's 4, on a phone) so that running cannot move the gun, and before the
	arms go on.
]]
local function leastDepth(built: Model, pose: Pose): number
	local camera = Workspace.CurrentCamera
	local near = -(camera and camera.NearPlaneZ or -0.5)
	local edge = near * math.tan(math.rad(47)) -- half the picture's height, that near
	local low, high = ModelFacing.extents(built, built:GetPivot())
	if pose.hip.Y + high.Y < -edge or pose.hip.X + low.X > edge * 2.2 then
		return 0
	end
	return math.min((high.Z + near) / -pose.hip.Z, 1)
end

--[[ One arm per gun, each round its own gun's grip rather than the model's. The
     pair has been spread by poseDualHalves, so the two hands end up as far apart as
     the guns are — which is the entire point of the spread. ]]
local function buildDualArms(built: Model, character: Model?, across: number)
	for _, entry in
		{
			{
				half = dual.right,
				run = ViewmodelArms.RightRun,
				chain = ViewmodelArms.RightChain,
				r6 = "Right Arm",
			},
			{
				half = dual.left,
				run = ViewmodelArms.LeftRun,
				chain = ViewmodelArms.LeftChain,
				r6 = "Left Arm",
			},
		}
	do
		local half = entry.half
		if half and half.Parent then
			--[[ The arm is placed against the PAIR's origin, like every other
			     arm in this file, but at the grip of its own gun — so the two
			     calls differ only in where the hand goes and which limbs are
			     cloned. ]]
			local gun = half:GetPivot()
			local grip = gun * ViewmodelArms.handleOf(half, gun, across, true)
			ViewmodelArms.build(
				built,
				character,
				built:GetPivot(),
				built:GetPivot():PointToObjectSpace(grip),
				entry.run,
				entry.chain,
				entry.r6,
				across
			)
		end
	end
end

local function buildArms(built: Model, definition: any)
	local ok, _, size = pcall(function()
		return built:GetBoundingBox()
	end)
	if not ok or not size then
		return
	end

	current.leastDepth = leastDepth(built, current.pose)

	local origin = built:GetPivot()
	-- Weapons point down -Z, so +Z is toward the shooter.
	local depth = math.max(size.Z, 0.4)
	local drop = math.max(size.Y, 0.25)
	local character = player.Character

	--[[
		ONE HAND, FOR A PISTOL AND FOR MELEE, and it closes round the handle.

		A sidearm is held in one: a second hand floating under the barrel looks far
		worse than none. And a blade has nothing where a forestock is, so on melee the
		second one hung somewhere past the tip. One-handed is the right default of the
		two for a bat and an axe as well: swung that way they read as a choice.

		A pair gets two, and neither is a support hand: each holds its own gun.

		A GUN CUT SHORT GETS TWO OF THAT SAME SIZE, when it has an attachment called
		Support to say where the second one goes. The pair at the end of this function
		is an avatar's own hands, a stud across, on a gun with a stock: round a
		Sawn-Off they were all there was to see.
	]]
	local across = -current.pose.hip.Z * ViewmodelArms.HandAcross
	local pistol = definition and definition.class == "Pistol"
	local melee = definition and definition.fireMode == "Melee"
	if dual.left and dual.right then
		buildDualArms(built, character, across)
		ViewmodelArms.release(character)
		return
	end
	local support = if pistol or melee then nil else findAttachment(built, { "Support" })
	-- A pistol whose magazine is seen to come out has the other hand bring one. It is out of the picture until then.
	local palm = if pistol then GunMotion.palmOf(built) else nil
	if pistol or melee or support then
		ViewmodelArms.build(
			built,
			character,
			origin,
			ViewmodelArms.handleOf(built, origin, across, pistol or support ~= nil),
			ViewmodelArms.RightRun,
			ViewmodelArms.RightChain,
			"Right Arm",
			across
		)
		local left = if support then origin:PointToObjectSpace(support.WorldPosition) else palm
		if left then
			ViewmodelArms.build(
				built,
				character,
				origin,
				left,
				ViewmodelArms.LeftRun,
				ViewmodelArms.LeftChain,
				"Left Arm",
				across
			)
		end
		ViewmodelArms.release(character)
		return
	end

	ViewmodelArms.build(
		built,
		character,
		origin,
		Vector3.new(0.02, -drop * ViewmodelArms.GripDrop, depth * ViewmodelArms.GripBack),
		ViewmodelArms.RightRun,
		ViewmodelArms.RightChain,
		"Right Arm"
	)
	ViewmodelArms.build(
		built,
		character,
		origin,
		Vector3.new(-0.04, -drop * ViewmodelArms.SupportDrop, -depth * ViewmodelArms.SupportForward),
		ViewmodelArms.LeftRun,
		ViewmodelArms.LeftChain,
		"Left Arm"
	)

	ViewmodelArms.release(character)
end

--[[ Every model gets a Muzzle. When the art did not ship one it is invented at
     the end of the barrel (ModelFacing.bore, now that pinPivot has pointed the
     pivot down it), or for a melee weapon in the middle of the front of its box,
     so the flash, the tracer origin and the ejection port have somewhere to be.

     One the artist did ship keeps its place and takes the gun's own axes, as the
     server gives the copies it prepares: the brass, the dropped magazine and the
     flash are laid out along it, and an attachment put on a part in Studio has
     whatever rotation that part has. ]]
local function ensureMuzzle(built: Model, host: BasePart, isGun: boolean): Attachment
	local existing = findAttachment(built, MUZZLE_NAMES)
	if existing then
		existing.WorldCFrame = CFrame.new(existing.WorldPosition) * built:GetPivot().Rotation
		return existing
	end
	local boxCFrame, size = built:GetBoundingBox()
	local attachment = Instance.new("Attachment")
	attachment.Name = "Muzzle"
	--[[ Marked invented, like the server's: ModelFacing must never read it back
	     as evidence of how the art was built. See
	     ModelFacing.InventedAttribute. ]]
	attachment:SetAttribute(ModelFacing.InventedAttribute, true)
	attachment.Parent = host
	local pivot = built:GetPivot()
	local bore = if isGun then ModelFacing.bore(built, pivot) else nil
	attachment.WorldCFrame = if bore
		then pivot * CFrame.new(bore)
		else boxCFrame * CFrame.new(0, 0, -size.Z * 0.5)
	return attachment
end

--[[ The model's sight, in pivot space, or nil for art that did not ship one.
     Measured once per swap: the model never moves relative to its own pivot. ]]
local function sightOffsetOf(built: Model): Vector3?
	--[[
		A pair has two sights, and which one this found was descendant order.

		That is not a decision, and unlike the grip it is not harmless either:
		the offset is a POSITION, subtracted from the aim pose to pull the sight
		onto the centre line. Solved against the right gun's sight it puts the
		right gun on the crosshair; against the left gun's it puts the left one
		there — and then `dual.centreShift` pushes the pair right on top of that,
		so a model whose halves happened to be built in the other order aims
		visibly wrong for no reason the player could ever see.

		So the right gun decides, or nothing does. The same rule pinPivot and
		adoptDualWeapon already follow: it is the half every other path in the
		game treats as the weapon. Falling back to a whole-model search when the
		right gun has no sight would reintroduce exactly the coin toss — it would
		find the left one — so a pair without a right sight aims off its centre,
		which is what centreShift is already there to do.
	]]
	local rightHalf = built:FindFirstChild("FL_Right")
	local sight = if rightHalf
		then findAttachment(rightHalf, SIGHT_NAMES)
		else findAttachment(built, SIGHT_NAMES)
	if not sight then
		return nil
	end
	local offset = built:GetPivot():Inverse() * sight.WorldPosition
	if offset.Magnitude > SIGHT_MAX_OFFSET then
		return nil
	end
	return offset
end

local function destroyModel()
	if model then
		model:Destroy()
		model = nil
	end
	GunMotion.clear()
	--[[ The loaded round lives INSIDE the model, so destroying it has already
	     taken the round with it — this only drops the stale reference and the
	     timer, which would otherwise have the sweep destroying a freed
	     instance. ]]
	roundContainer = nil
	roundExpiry = 0
	muzzle = nil
	dual.left = nil
	dual.right = nil
	dual.muzzleLeft = nil
	dual.muzzleRight = nil
	dual.nextIsLeft = false
	dual.centreShift = 0
	flash = nil
	flashUntil = 0
	current.sightOffset = nil
end

local function buildFlash(definition: any)
	if not model or not muzzle or not definition or definition.muzzleFlashSize <= 0 then
		return
	end

	--[[ One flash, reused for every shot, parented inside the model so PivotTo
	     carries it along. Creating and destroying a flash per round is the kind
	     of allocation that only shows up as a stutter at 900rpm.

	     Until the first shot its part is the size of the glowing box it used to be.
	     buildArms measures the model with the flash in it, and that is the size
	     every hand in the game was placed by. ]]
	local size = definition.muzzleFlashSize
	flash = MuzzleFlash.new(model, "FL_MuzzleFlash", MuzzleFlash.Own)
	local part = flash.part
	part.Size = Vector3.new(0.35 * size, 0.35 * size, 0.5 * size)
	part.CFrame = muzzle.WorldCFrame

	local light = Instance.new("PointLight")
	light.Color = definition.tracerColor
	light.Range = FLASH_LIGHT_RANGE * size
	light.Brightness = FLASH_LIGHT_BRIGHTNESS
	light.Enabled = false
	light.Shadows = false
	light.Parent = part

	--[[
		The two particle layers that make a shot read as a shot.

		Sparks are the fast, bright, directional half — unburnt powder thrown
		forward down the barrel line, gone inside a tenth of a second. Smoke is
		the slow half: a small puff that lingers just long enough to still be
		there for the next round, so sustained fire leaves a wisp hanging by the
		muzzle instead of each shot looking identical and separate.

		Both are Emit()-on-demand with Rate 0, so they cost nothing between shots
		and never need to be enabled and disabled. One pair per weapon, built
		here with the flash and destroyed with it — at the Vector's 1100rpm,
		creating emitters per shot is eighteen instances a second and eighteen
		more for the collector.
	]]
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "FL_MuzzleSparks"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Rate = 0
	sparks.Enabled = false
	--[[ Out of the front, which on this part is the end of the barrel. An emitter
	     left alone throws from the TOP of its part, so the powder went up. ]]
	sparks.EmissionDirection = Enum.NormalId.Front
	--[[ Slivers along the way they fly. The picture is a four-pointed star, and a
	     handful of those beside a barrel is a sparkler. Squash is negative because
	     this orientation lays the picture's WIDTH along the flight, and they are not
	     spun, which would turn them off it. ]]
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Squash = NumberSequence.new(-4)
	sparks.Speed = NumberRange.new(14 * size, 26 * size)
	sparks.Lifetime = NumberRange.new(0.04, 0.11)
	sparks.SpreadAngle = Vector2.new(14, 14)
	sparks.Acceleration = Vector3.new(0, -28, 0)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Color = ColorSequence.new(definition.tracerColor)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2 * size),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new(0)
	sparks.Parent = part

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "FL_MuzzleSmoke"
	--[[ Said out loud: an emitter left alone draws the engine's sparkle, and for a
	     long time this one hung big grey stars over the gun. ]]
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = 0
	smoke.Enabled = false
	--[[ Off to the right, where the brass goes. Straight up from the muzzle is
	     straight through whatever is in the sights. ]]
	smoke.EmissionDirection = Enum.NormalId.Right
	smoke.Speed = NumberRange.new(1.4 * size, 3 * size)
	smoke.Drag = 2
	smoke.Lifetime = NumberRange.new(0.35, 0.6)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-60, 60)
	smoke.SpreadAngle = Vector2.new(24, 24)
	--[[ Drifts UP, not down. Hot gas rises, and a puff that falls reads as dust
	     kicked off the gun rather than as something that just burned. ]]
	smoke.Acceleration = Vector3.new(0, 1.5, 0)
	smoke.LightEmission = 0.1
	smoke.LightInfluence = 1
	smoke.Color = ColorSequence.new(Color3.fromRGB(168, 164, 158))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12 * size),
		NumberSequenceKeypoint.new(1, 0.7 * size),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.3, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Parent = part

	flash.light = light
	flash.sparks = sparks
	flash.smoke = smoke
	flash.smokeAt = 0
end

--[[
	Swaps the weapon in frame. Cheap enough to call on every attribute change:
	it early-outs when neither the id nor what is on the gun has moved, and a real
	swap is one clone. `text` is the line of its build (Util/GunBuild) and `tag` its
	name; without them it is the gun as it was made.
]]
function ViewmodelController:setWeapon(weaponId: string?, definition: any, text: string?, tag: string?)
	local look = if weaponId then GunMotion.lookOf(weaponId, text) else ""
	if current.weaponId == weaponId and current.look == look and model then
		current.definition = definition
		current.text = text
		self:setTag(tag)
		return
	end

	destroyModel()
	current.weaponId = weaponId
	current.definition = definition
	current.text, current.tag, current.look = text, tag or "", look
	current.pose = poseFor(weaponId, definition)

	--[[ Nor the previous gun's inspect. The clock is in seconds rather than tied
	     to a model, so a swap mid-inspect would have carried the remainder onto
	     whatever was drawn next. ]]
	current.inspectClock = -1
	--[[ Nor which way the last weapon was mid-swing. Drawing a machete should
	     always open with the same stroke. ]]
	current.swingSign = 1
	current.spent = 0

	-- A weapon swap must not inherit the previous gun's recoil; the springs are
	-- reset rather than left to settle, which would look like a flinch.
	kickPosition:reset(Vector3.zero)
	kickRotation:reset(Vector3.zero)
	swayPosition:reset(Vector3.zero)
	swayRotation:reset(Vector3.zero)

	if not weaponId then
		return
	end
	--[[
		── A NATIVE TOOL HAS NO VIEWMODEL, AND MUST NOT ────────────────────────
		The four Brickbattle weapons are real Roblox Tools. The engine welds a
		Tool's Handle into the character's right hand the moment it is equipped,
		and in first person you are looking down that hand — so the weapon is
		already drawn, by Roblox, from the author's own model.

		A viewmodel on top of that is a second copy of the same gun floating in
		front of the first, moving on different springs. The reset above still
		runs, so swapping AWAY from one leaves nothing of the last weapon behind;
		this returns before anything is built. See NativeToolService.
	]]
	if typeof(definition) == "table" and definition.nativeTool then
		return
	end

	local pose = current.pose
	local template = findTemplate(weaponId, definition)
	local built: Model
	--[[ Whether this is the artist's model or a stand-in built here, carried down
	     to pinPivot: WeaponConfig.modelRotation turns the one and not the other. ]]
	local supplied = template ~= nil
	if template then
		built = template:Clone()
		-- Before anything is measured: its sight, its muzzle and where the left hand goes may be new ones.
		GunMotion.dress(built, weaponId, text, tag)
	else
		built = buildFallback(weaponId, definition, pose)
	end

	prepare(built)
	local host = attachmentHost(built)
	if not host then
		-- A model with no parts cannot be posed; fall back rather than render
		-- an invisible weapon the player will read as a bug.
		built:Destroy()
		built = buildFallback(weaponId, definition, pose)
		prepare(built)
		host = attachmentHost(built) :: BasePart
		supplied = false
	end

	built.Name = "FL_Viewmodel"
	pinPivot(built, definition, supplied)
	-- Fit before measuring anything off the model: the muzzle, the sight and the
	-- flash are all placed against its final geometry.
	local held = GunMotion.held(built, pose)
	if held then
		current.pose = held
	else
		fitScale(built, pose)
	end
	current.pose = GunMotion.toTheGlass(built, weaponId, current.pose, definition)

	model = built
	--[[ Before the muzzle: a pair's halves are moved by this, and the muzzle
	     attachments hang off them. Measuring the muzzle first would record where
	     the guns were in the model rather than where they are in the hand. ]]
	if poseDualHalves(built) then
		dual.muzzleRight = findMuzzleIn(dual.right)
		dual.muzzleLeft = findMuzzleIn(dual.left)
		muzzle = dual.muzzleRight
	end
	--[[ The fallback is also the ordinary path: one gun, one muzzle, invented at
	     the end of its barrel when the art shipped none. ]]
	if not muzzle then
		muzzle = ensureMuzzle(built, host, not (definition and definition.class == "Melee"))
	end
	current.sightOffset = sightOffsetOf(built)

	buildFlash(definition)

	--[[ Arms go on LAST, and that ordering is load-bearing: an invented muzzle is
	     looked for among the parts of the model and the sight offset is measured
	     off it too, so adding a forearm before either of them could put the muzzle
	     flash on the player's elbow. ]]
	buildArms(built, definition)
	GunMotion.fit(
		built,
		tonumber(definition and definition.magSize) or 1,
		definition ~= nil and definition.class == "Pistol",
		if definition ~= nil and definition.class == "Launcher" then weaponId else nil
	)

	local camera = Workspace.CurrentCamera
	if camera and not current.hidden then
		built.Parent = camera
	end
end

--[[ Its name alone, which is no swap: the gun stays in the hands and goes on with what it was doing.
     Only where the plate on it cannot say the new one is it made again. ]]
function ViewmodelController:setTag(tag: string?)
	local new = tag or ""
	if new == current.tag then
		return
	end
	current.tag = new
	local weaponId = current.weaponId
	if weaponId and model and not GunMotion.rename(model, new) then
		current.weaponId = nil
		self:setWeapon(weaponId, current.definition, current.text, new)
	end
end

-- ── shells ──────────────────────────────────────────────────────────────────

--[[
	Brass, by calibre.

	The pool used to be one shape for every gun in the game, which meant a
	shotgun threw the same little rifle case a Vector did. AmmoConfig now names a
	calibre per weapon, and each calibre gets its own small pool built the first
	time a gun that uses it is drawn.

	Pools are per calibre rather than per weapon on purpose: sixteen guns share
	six calibres, so a full loadout costs six pools instead of sixteen, and
	swapping between two rifles that both eject 5.56 reuses the same brass.

	If the artist has supplied a real model at
	`ReplicatedStorage.Assets.Ammo.Casings.<name>` it is cloned; otherwise the
	pool is blocks at the size AmmoConfig gives, which is still the right SHAPE
	per calibre and is most of what the eye is reading at this distance.
]]
local CASING_POOL = 18

type CasingSlot = {
	container: Instance,
	root: BasePart,
	parts: { BasePart },
}

type CasingPool = {
	slots: { CasingSlot },
	expiry: { number },
	cursor: number,
	definition: any,
}

local casingPools: { [string]: CasingPool } = {}
local casingFolder: Folder? = nil

local function ensureCasingFolder(): Folder
	if casingFolder then
		return casingFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "FL_Casings"
	folder.Parent = Workspace
	casingFolder = folder
	trove:add(folder)
	return folder
end

--[[
	Finds a supplied model, or nil. Returns the instance AS IS — a BasePart or a
	Model — because AmmoFactory builds real multi-part cartridges (a bottleneck
	case is a body, a shoulder and a neck) and taking only the first part out of
	one would leave the player watching a floating case mouth.
]]
local function findAmmoTemplate(folderName: string, name: string): Instance?
	if name == "" then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local ammo = assets and assets:FindFirstChild(AmmoConfig.FolderName)
	local group = ammo and ammo:FindFirstChild(folderName)
	local entry = group and group:FindFirstChild(name)
	if entry and (entry:IsA("BasePart") or entry:IsA("Model")) then
		return entry
	end
	return nil
end

--[[
	Turns a template into something the pool can throw.

	Returns the container to parent and reparent, the single part to apply
	velocity to, and every part in it so visibility can be toggled. A model
	arrives already welded to its PrimaryPart, so moving that one part carries
	the rest — which is why the pool never has to know how many pieces a
	cartridge is made of.
]]
local function instantiateAmmo(
	template: Instance?,
	fallbackSize: Vector3,
	fallbackColor: Color3,
	fallbackMaterial: Enum.Material
): (Instance, BasePart, { BasePart })
	if template then
		local clone = template:Clone()
		local root: BasePart?
		if clone:IsA("BasePart") then
			clone:ClearAllChildren()
			root = clone
		else
			local model = clone :: Model
			root = model.PrimaryPart
			if not root then
				local best, bestVolume = nil, -1
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						local volume = part.Size.X * part.Size.Y * part.Size.Z
						if volume > bestVolume then
							best, bestVolume = part, volume
						end
					end
				end
				root = best
			end
		end

		if root then
			local parts = {}
			if clone:IsA("BasePart") then
				parts[1] = clone :: BasePart
			else
				for _, part in clone:GetDescendants() do
					if part:IsA("BasePart") then
						table.insert(parts, part)
					end
				end
			end
			return clone, root, parts
		end
		clone:Destroy()
	end

	local block = Instance.new("Part")
	block.Size = fallbackSize
	block.Color = fallbackColor
	block.Material = fallbackMaterial
	return block, block, { block }
end

--[[ Applies the properties every piece of thrown ammunition needs, whether it is
     one part or seven. Only the root carries collision; the rest ride along
     welded, which keeps the physics cost of a bottleneck case identical to a
     block's. ]]
local function configureAmmo(root: BasePart, parts: { BasePart }, collide: boolean)
	for _, part in parts do
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Anchored = false
		part.Massless = part ~= root
		part.CanCollide = collide and part == root
		--[[ Debris never collides with a survivor or an infected, which is what
		     stops a magazine's worth of brass from nudging a player off a ledge.
		     The group is registered by the server bootstrap; if this client got
		     here first, non-colliding brass is the safe failure. ]]
		local ok = pcall(function()
			part.CollisionGroup = "Debris"
		end)
		if not ok then
			part.CanCollide = false
		end
	end
end

local function setAmmoVisible(parts: { BasePart }, visible: boolean)
	for _, part in parts do
		part.Transparency = if visible then 0 else 1
	end
end

--[[
	Builds the pool for one calibre, on first use.

	Per calibre rather than per weapon: sixteen guns share six calibres, so a full
	loadout costs six pools instead of sixteen, and swapping between two rifles
	that both eject 5.56 reuses the same brass. Everything is parked anchored and
	invisible until it is thrown, so an idle pool costs no physics at all.
]]
local function buildCasingPool(calibre: string, definition: any): CasingPool
	local folder = ensureCasingFolder()
	local template = findAmmoTemplate(AmmoConfig.CasingFolder, definition.model)

	local pool: CasingPool = { slots = {}, expiry = {}, cursor = 0, definition = definition }

	for index = 1, CASING_POOL do
		local container, root, parts =
			instantiateAmmo(template, definition.size, definition.color, definition.material)

		container.Name = "FL_Casing_" .. calibre
		configureAmmo(root, parts, true)
		setAmmoVisible(parts, false)
		for _, part in parts do
			part.Anchored = true
		end
		container.Parent = folder

		pool.slots[index] = { container = container, root = root, parts = parts }
		pool.expiry[index] = 0
	end

	casingPools[calibre] = pool
	return pool
end

--[[ `beside` is for one that is tipped out of an opened gun and not thrown by a shot:
     how far to the side of the first, because two leave together. `mouth` is where the
     chambers of one that is seen to open are (GunMotion.breech): it falls out behind them. ]]
local function ejectShell(beside: number?, mouth: CFrame?)
	if not muzzle then
		return
	end

	local entry = AmmoConfig.forWeapon(current.weaponId)
	local calibre = entry and entry.casing or ""
	if calibre == "" then
		return -- melee, and anything else that does not throw brass
	end

	local definition = AmmoConfig.Casings[calibre]
	if not definition then
		return
	end

	local pool = casingPools[calibre] or buildCasingPool(calibre, definition)
	pool.cursor = (pool.cursor % CASING_POOL) + 1
	local slot = pool.slots[pool.cursor]
	if not slot then
		return
	end
	local shell = slot.root

	--[[ Out of the right of the weapon, back from the muzzle by a fraction of the
	     weapon's own length rather than by a fixed distance — a constant tuned
	     for a rifle throws a pistol's brass out of the barrel. ]]
	local base = if mouth
		then mouth * CFrame.new(beside or 0, 0, if beside then 0.12 else 0)
		else muzzle.WorldCFrame * CFrame.new(0.18 + (beside or 0), 0, current.pose.length * 0.45)
	for _, part in slot.parts do
		part.Anchored = false
	end
	setAmmoVisible(slot.parts, true)
	--[[ The root carries the assembly: every other piece is welded to it. Out of an open breech it
	     comes as it lay in there, brass last, and the ones built here lie along their own X. ]]
	local turn = if mouth
		then (if shell.Size.X > shell.Size.Z then math.pi / 2 else 0)
		else math.random() * math.pi * 2
	shell.CFrame = base * CFrame.Angles(0, turn, 0)
	-- A mouth with nothing beside it is the port in the side of a pump gun, and not an open breech.
	local breech = mouth ~= nil and beside ~= nil
	local sideways = if breech
		then (beside or 0) * 2
		elseif beside then definition.ejectSpeed * 0.25
		else definition.ejectSpeed
	shell.AssemblyLinearVelocity = base.RightVector * sideways
		+ base.UpVector * definition.ejectUp
		- base.LookVector * (if breech then definition.ejectSpeed * 0.45 else 0)
	shell.AssemblyAngularVelocity = Vector3.new(
		(math.random() - 0.5) * definition.spin,
		(math.random() - 0.5) * definition.spin,
		(math.random() - 0.5) * definition.spin
	)
	pool.expiry[pool.cursor] = os.clock() + definition.lifetime
end

local function stepShells(now: number)
	for _, pool in casingPools do
		for index = 1, CASING_POOL do
			local expiry = pool.expiry[index]
			if expiry > 0 and now >= expiry then
				local slot = pool.slots[index]
				if slot then
					slot.root.AssemblyLinearVelocity = Vector3.zero
					setAmmoVisible(slot.parts, false)
					for _, part in slot.parts do
						part.Anchored = true
					end
				end
				pool.expiry[index] = 0
			end
		end
	end
end

-- ── magazines ───────────────────────────────────────────────────────────────

--[[
	The dropped magazine.

	Worth its own system rather than reusing the brass pool, because it is the
	one piece of ammunition the player genuinely looks at: it falls out of frame
	over about a second at arm's length, and it is the clearest signal in the
	game that a reload is happening and how far through it you are.

	One at a time is enough — a second reload before the first magazine has
	landed simply recycles it.
]]
local MAGAZINE_LIFETIME = 4
local magazineContainer: Instance? = nil
local magazineExpiry = 0

local function dropMagazine()
	local definition = AmmoConfig.magazineFor(current.weaponId)
	-- A shell-by-shell weapon has no magazine to drop; the shotgun's reload reads
	-- through the pump and the shells instead.
	if not definition or definition.perShellRound then
		return
	end
	if not model or not muzzle then
		return
	end

	local folder = ensureCasingFolder()

	if magazineContainer then
		magazineContainer:Destroy()
		magazineContainer = nil
	end

	local template = findAmmoTemplate(AmmoConfig.MagazineFolder, definition.model)
	local container, root, parts =
		instantiateAmmo(template, definition.size, definition.color, definition.material)

	container.Name = "FL_Magazine"
	configureAmmo(root, parts, true)
	setAmmoVisible(parts, true)

	-- Out of the magazine well: under the receiver, behind the muzzle.
	local well = muzzle.WorldCFrame * CFrame.new(0, -0.28, current.pose.length * 0.55)
	--[[ Moved whole, with its root in the well. A weld holds nothing together
	     until it is in the world, and this is not yet: writing the root's CFrame
	     alone left every other piece where the model was built. ]]
	container:PivotTo(well * root.CFrame:ToObjectSpace(container:GetPivot()))
	root.AssemblyLinearVelocity = -well.UpVector * definition.dropSpeed
		+ well.LookVector * (definition.dropSpeed * 0.25)
	root.AssemblyAngularVelocity =
		Vector3.new((math.random() - 0.5) * 6, (math.random() - 0.5) * 4, (math.random() - 0.5) * 6)
	container.Parent = folder

	magazineContainer = container
	magazineExpiry = os.clock() + MAGAZINE_LIFETIME
end

--[[
	The round in the hand, on a weapon that loads them one at a time.

	AmmoConfig has described this for as long as it has existed — "the round the
	hand carries to the loading port on each shell of a reload", and a flare
	shell coloured so that "the round in the hand and the light it becomes are
	obviously the same object". Both entries were written, tuned, documented in
	AMMO_MODELS.md, and never drawn: `dropMagazine` returns early on
	perShellRound and `onShellLoaded` only kicked the camera.

	So this is the missing half rather than a new feature. Four weapons have been
	reloading invisible ammunition.

	── IT IS HELD, NOT THROWN ──────────────────────────────────────────────────
	Every other piece of ammunition in this file is debris: it is given a
	velocity and left to the solver. This one is the opposite — it is ANCHORED
	and parented into the viewmodel, so it travels with the gun while the hand
	carries it, and it is taken away rather than allowed to fall. A shell that
	dropped to the floor would read as one being ejected, which is the thing that
	happens when you FIRE.

	One at a time. A second shell before the first has gone recycles it, the same
	rule the magazine follows, because a shotgun at 0.42 seconds a shell would
	otherwise stack seven of them in the air.
]]
local ROUND_LIFETIME = 0.45
-- A shell that takes longer than this to load is a reload by itself: the flare gun's 3.6 seconds.
local LONG_SHELL = 1

local function clearLoadedRound()
	if roundContainer then
		roundContainer:Destroy()
		roundContainer = nil
	end
	roundExpiry = 0
end

local function showLoadedRound(seconds: number)
	local definition = AmmoConfig.magazineFor(current.weaponId)
	if not definition or not definition.perShellRound then
		return
	end
	if not model or not muzzle then
		return
	end

	clearLoadedRound()

	local template = findAmmoTemplate(AmmoConfig.MagazineFolder, definition.model)
	local container, root, parts =
		instantiateAmmo(template, definition.size, definition.color, definition.material)

	container.Name = "FL_LoadedRound"
	configureAmmo(root, parts, false)
	setAmmoVisible(parts, true)
	for _, part in parts do
		--[[ Anchored: it is parented INTO the viewmodel, so it inherits the gun's
		     motion for free and needs no physics at all. An unanchored part in a
		     model the camera drags every frame is a part the solver fights. ]]
		part.Anchored = true
	end

	--[[ Which way it lies. A round is longer than it is wide, so its longest side
	     goes along the barrel, whichever axis its maker drew it on: Z with the
	     nose at -Z, as docs/AMMO_MODELS.md asks; X, which is how a Cylinder
	     lies; or Y, a shell stood on its base. The axes are those of the Model's
	     PrimaryPart, when it has one, and not the world's: one turned about to
	     lie on Z, as a Cylinder has to be, may put the nose at the back, which
	     is why that document asks for its front to look toward the nose. ]]
	local box, size = root.CFrame, root.Size
	if container:IsA("Model") then
		box, size = container:GetBoundingBox()
	end
	local lie = CFrame.identity
	if container:GetAttribute(AmmoConfig.NoseAttribute) then
		lie = CFrame.identity -- its maker has said that the nose is at -Z
	elseif size.X > size.Z and size.X >= size.Y then
		lie = CFrame.Angles(0, math.rad(90), 0)
	elseif size.Y > size.Z then
		lie = CFrame.Angles(math.rad(-90), 0, 0)
	end

	--[[ Beside the gun, level with the barrel and back from the muzzle, clear of
	     it by the round's own girth. On the LEFT, which is the side the player
	     looks at: a gun is held low and to the right and a reload tips its top
	     toward the eye, so a round under it, or on its far side, is behind it.

	     PivotTo, so ALL of it goes. Two anchored parts never follow one another,
	     welded or not: writing one part's CFrame here took that part to the hand
	     and left the rest of the round where it was built. By the middle of the
	     box round it rather than by a part, because which piece of a round is
	     the biggest, and which way that piece is turned, is its maker's affair. ]]
	local girth = math.min(size.X, size.Y, size.Z)
	local hand = muzzle.WorldCFrame * CFrame.new(-(girth * 0.5 + 0.12), 0, current.pose.length * 0.42)
	container:PivotTo(hand * lie * box:ToObjectSpace(container:GetPivot()))
	container.Parent = model

	roundContainer = container
	roundExpiry = os.clock() + seconds
end

local function stepMagazine(now: number)
	if magazineContainer and magazineExpiry > 0 and now >= magazineExpiry then
		magazineContainer:Destroy()
		magazineContainer = nil
		magazineExpiry = 0
	end
	--[[ And the round in the hand, on the same tick. It is parented into the
	     viewmodel rather than to the world, so a weapon swap destroys it for
	     free — this is only for the ordinary case where the shell simply goes
	     into the gun and the hand comes back empty. ]]
	if roundContainer and roundExpiry > 0 and now >= roundExpiry then
		clearLoadedRound()
	end
end

-- ── feedback the weapon controller drives ───────────────────────────────────

--[[ One shot: the flash, the punch and the brass, all on this frame. ]]
function ViewmodelController:onFired(definition: any, _seed: number)
	-- Shooting ends the inspect. See ViewmodelController.inspect.
	current.inspectClock = -1

	if not definition then
		return
	end

	-- One brace factor covers the punch and the rise below, because the pitch is
	-- derived from the kickback rather than tuned separately.
	local kickback = definition.kickback * (1 - current.aimAlpha * (1 - KICK_AIM_SCALE))
	local speed = kickPosition.speed
	--[[ Back along the barrel, up, and a touch to the left, so a burst walks
	     rather than pistons. The lateral component is signed randomly, which is
	     the difference between a gun that lives and one that repeats. ]]
	kickPosition:impulse(
		Vector3.new(
			kickback * 0.25 * (if math.random() < 0.5 then -1 else 1) * speed * IMPULSE_GAIN,
			kickback * 0.35 * speed * IMPULSE_GAIN,
			kickback * speed * IMPULSE_GAIN
		)
	)

	local rotationSpeed = kickRotation.speed
	local pitch = math.rad(kickback * KICK_PITCH_PER_STUD)
	kickRotation:impulse(
		Vector3.new(
			pitch * rotationSpeed * IMPULSE_GAIN,
			pitch * 0.25 * (math.random() - 0.5) * rotationSpeed * IMPULSE_GAIN,
			pitch * 0.4 * (math.random() - 0.5) * rotationSpeed * IMPULSE_GAIN
		)
	)

	--[[
		A PAIR TAKES TURNS.

		One flash, moved to whichever gun just fired, rather than two flashes
		alternately shown: the flash carries a light and two PointLights strobing
		on and off at 620rpm is both more expensive and worse-looking than one
		that moves. It goes where `muzzle` goes, below, and so does the tracer —
		they are read from the same place one line apart, and a tracer from the
		other hand is the tell that would make this look broken.
	]]
	if dual.muzzleLeft and dual.muzzleRight then
		local firing = if dual.nextIsLeft then dual.muzzleLeft else dual.muzzleRight
		GunMotion.fired(dual.nextIsLeft)
		dual.nextIsLeft = not dual.nextIsLeft
		if firing then
			muzzle = firing
		end
	end

	-- (A string throws no fire and no sparks.)
	if flash and muzzle and definition.muzzleFlashSize > 0 then
		local now = os.clock()
		local camera = Workspace.CurrentCamera
		flash:show(muzzle.WorldCFrame, definition, if camera then camera.CFrame else nil)
		--[[ Less of it in front of something white, or close to a wall, as the flashlight does it: a white
		     wall lit by every shot of an SMG is a white screen ten times a second. ]]
		local torch = Registry.find("FlashlightController")
		local share = if torch and typeof(torch.getShare) == "function" then torch:getShare() else 1
		flash.light.Brightness = FLASH_LIGHT_BRIGHTNESS * share ^ 0.75
		flash.light.Enabled = true
		flashUntil = now + FLASH_SECONDS

		--[[ Scaled by the weapon's own flash size, so a .357 throws a handful of
		     sparks and the shotgun throws a fistful. A shell-fed gun that emitted
		     the same count as a Vector would read as identical at every calibre. ]]
		local scale = definition.muzzleFlashSize
		flash.sparks:Emit(math.max(math.floor(MUZZLE_SPARKS * scale * muzzleSparkScale), 3))
		if now >= flash.smokeAt then
			flash.smokeAt = now + MUZZLE_SMOKE_EVERY / muzzleSmokeScale
			flash.smoke:Emit(math.max(math.floor(MUZZLE_SMOKE * scale * muzzleSmokeScale), 1))
		end
	end

	if definition.shellEject then
		-- Out of a gun whose fore-end or bolt is seen to move it comes with that, or it falls out of the chambers: see update.
		if not GunMotion.keeps() then
			ejectShell(nil, GunMotion.port(model))
		end
	else
		current.spent += 1
	end
end

--[[ The empty click has to be felt before the number is read. A short downward
     nudge is enough: the weapon dips, nothing happens, and the player knows. ]]
--[[
	Where the barrel actually is, in world space, or nil when nothing is drawn.

	WeaponController raycasts from the CAMERA — you shoot where you look, and
	that must not change — but a tracer drawn from the camera appears to leave
	the player's face, because in first person the gun sits below and to the
	right of the eye. The hit point is the same either way; only the line
	between differs, and drawing it from here is what makes a shot look like it
	came out of the gun.

	The attachment and not only where it is: a shot is on screen for some five
	frames, and the gun has moved on in every one of them. Whoever draws it asks
	the attachment again until the round has left the barrel.

	Nil while the viewmodel is hidden (third person, spectating, downed with no
	model). The gun in the character's hands stands in for it then, and without
	one the camera: a tracer from slightly the wrong place beats no tracer at all.
]]
function ViewmodelController:getMuzzle(): Attachment?
	return if model and not current.hidden then muzzle else nil
end

--[[
	Turn the gun over so the player can look at it.

	Reached by re-selecting the weapon slot you are already holding — see
	InputController.forward, which is where the same "press it again" rule already
	commits a consumable. Costs nothing, so unlike that one it is not restricted
	to the schemes with no better option: a desktop player pressing 1 twice gets a
	look at their rifle, and a phone player tapping the tile they are already on
	gets the same thing with no ninth button on the pad.

	Re-pressing RESTARTS it rather than being ignored. A player pressing again is
	asking for another look, and swallowing that reads as the key not working.
]]
function ViewmodelController:inspect()
	if not model or current.hidden or current.aiming or current.reloading then
		return
	end
	current.inspectClock = 0
end

function ViewmodelController:onDryFire()
	local speed = kickPosition.speed
	kickPosition:impulse(Vector3.new(0, -0.05 * speed * IMPULSE_GAIN, 0.02 * speed * IMPULSE_GAIN))
end

function ViewmodelController:onReloadStarted(definition: any, perShell: boolean)
	current.inspectClock = -1

	-- A gun with moving pieces of its own is reloaded by those: see update.
	if GunMotion.reloads() then
		current.reloading = true
		return
	end
	dropMagazine()
	-- A gun that breaks open tips out what it has fired, now. A launcher has no case to tip.
	for index = 1, current.spent do
		ejectShell((index - 1) * 0.12)
	end
	current.spent = 0
	--[[
		A weapon that loads one round and is not shell-fed shows it for the whole
		reload rather than per shell, because there is only one.

		That is the RPG-7 and the classic rocket launcher: four seconds of
		putting a rocket down a tube, which is the single most visible piece of
		ammunition in the game and was previously four seconds of holding
		nothing. (The RPG-7 and its Walrus Spec only come by here when no
		rocket of their own is found on them: see Weapon/Guns/TubeLoad.) The per-shell weapons take the other branch and get one round
		per shell, from onShellLoaded below.

		The flare gun is one of those, but its one shell IS its reload, so that
		shell is in the hand the whole way to the breech too. Shown only once it
		had gone in, it was there for the last half second of nearly four.
		onShellLoaded takes it away; the time given here is only a backstop.
	]]
	if not perShell then
		local reloadTime = if definition then tonumber(definition.reloadTime) else nil
		showLoadedRound(math.max((reloadTime or 1) * 0.8, ROUND_LIFETIME))
	else
		local each = if definition then tonumber(definition.reloadPerShell) or 0 else 0
		if each > LONG_SHELL then
			showLoadedRound(each + ROUND_LIFETIME)
		end
	end
	current.reloading = true
end

function ViewmodelController:onShellLoaded(seconds: number?)
	local speed = kickPosition.speed
	kickPosition:impulse(Vector3.new(0, -0.03 * speed * IMPULSE_GAIN, 0.03 * speed * IMPULSE_GAIN))
	--[[ One shell, carried to the port, for less than the time the next one takes
	     to arrive — so there is a beat of empty hand between them and the reload
	     reads as a rhythm rather than as a shell permanently stuck to the gun.
	     Off the time a shell takes now, `seconds`: the shotguns load one every
	     0.38 to 0.42 seconds, and three quarters of that once the team has FIELD
	     DRILL, which is sooner than ROUND_LIFETIME is over. ]]
	if GunMotion.reloads() then
		return -- its own shell is what the hand has brought
	end
	local each = seconds
		or (if current.definition then tonumber(current.definition.reloadPerShell) or 0 else 0)
	if each > LONG_SHELL then
		clearLoadedRound() -- it was in the hand all this while, and has just gone in
	else
		showLoadedRound(if each > 0 then math.min(ROUND_LIFETIME, each * 0.7) else ROUND_LIFETIME)
	end
end

function ViewmodelController:onReloadFinished(_completed: boolean)
	current.reloading = false
	--[[ Whatever was in the hand goes with the reload, however it ended. A
	     cancelled reload — firing out of it, going down, swapping weapon — must
	     not leave a shell floating in front of the gun. ]]
	clearLoadedRound()
end

-- Whether the gun in hand has a fore-end that is seen to be worked: that takes a moment. Not behind a menu.
function ViewmodelController:pumps(): boolean
	return model ~= nil and not current.hidden and GunMotion.pumps()
end

-- Whether it shuts by itself after the last shell, and is heard to: nothing has to be worked then.
function ViewmodelController:shuts(): boolean
	return model ~= nil and not current.hidden and GunMotion.shuts()
end

--[[ The pump, the bolt, the slide — whatever the weapon calls it, the hand
     moves and the weapon rocks. Sharp and short; this is punctuation. ]]
function ViewmodelController:onPump()
	GunMotion.pump()
	local speed = kickPosition.speed
	kickPosition:impulse(Vector3.new(0, 0.04 * speed * IMPULSE_GAIN, 0.16 * speed * IMPULSE_GAIN))
	local rotationSpeed = kickRotation.speed
	kickRotation:impulse(Vector3.new(math.rad(4) * rotationSpeed * IMPULSE_GAIN, 0, 0))
end

--[[
	A swing, and the next one comes back the other way.

	Every stroke used to be the identical impulse on all six axes, so a knife at
	two and a half swings a second was the same frame played over and over — which
	does not read as swinging, it reads as the viewmodel stuttering. A person
	swinging a machete alternates, because the arm has to come back before it can
	go again.

	Only the LATERAL terms flip. The downward pitch and the pull toward the body
	stay as they are: a swing always comes down and always comes in, and mirroring
	those would turn every second stroke into an uppercut thrown backwards.

	The sign is stored per weapon rather than globally, and reset on a swap, so
	drawing a machete always opens with the same stroke instead of inheriting
	whichever way the last knife happened to leave it.
]]
--[[
	How a lunge differs from a slash, in the hands.

	An arc alternates left and right and rolls the weapon over; a THRUST goes
	forward and does not. So a lunge drops the side-to-side entirely and spends
	all of it on depth, which is what makes the two read as different attacks
	from inside the player's own view rather than as the same swing that happened
	to do more damage.

	It also does NOT flip swingSign. The alternation belongs to the arc, and a
	thrust that consumed a turn of it would leave the next real swing coming from
	the same side as the last one.
]]
local LUNGE_DEPTH = 2.6
local LUNGE_DROP = math.rad(-26)

function ViewmodelController:onMeleeSwing(definition: any, lunging: boolean?)
	current.inspectClock = -1

	local reach = if definition then definition.kickback else 0.3
	local speed = kickPosition.speed
	local rotationSpeed = kickRotation.speed

	if lunging then
		kickPosition:impulse(Vector3.new(0, 0, -reach * LUNGE_DEPTH * speed * IMPULSE_GAIN))
		kickRotation:impulse(Vector3.new(LUNGE_DROP * rotationSpeed * IMPULSE_GAIN, 0, 0))
		return
	end

	local sign = current.swingSign
	current.swingSign = -sign

	kickPosition:impulse(
		Vector3.new(
			-reach * 1.6 * speed * IMPULSE_GAIN * sign,
			-reach * 0.8 * speed * IMPULSE_GAIN,
			-reach * 1.2 * speed * IMPULSE_GAIN
		)
	)
	kickRotation:impulse(
		Vector3.new(
			math.rad(-18) * rotationSpeed * IMPULSE_GAIN,
			math.rad(26) * rotationSpeed * IMPULSE_GAIN * sign,
			math.rad(-30) * rotationSpeed * IMPULSE_GAIN * sign
		)
	)
end

--[[ Which way the next swing goes on the screen, 1 to the right and -1 to the left: what
     it cuts off flies that way (server/Combat/MeleeKills). ]]
function ViewmodelController:getSwingSide(): number
	return -current.swingSign
end

--[[ The shove is a shoulder-and-forearm push. It throws the weapon out of frame
     hard, which is exactly the cost the verb is supposed to have. ]]
function ViewmodelController:onShove()
	current.inspectClock = -1

	local speed = kickPosition.speed
	kickPosition:impulse(
		Vector3.new(-0.35 * speed * IMPULSE_GAIN, -0.2 * speed * IMPULSE_GAIN, -0.5 * speed * IMPULSE_GAIN)
	)
	local rotationSpeed = kickRotation.speed
	kickRotation:impulse(Vector3.new(math.rad(-14) * rotationSpeed * IMPULSE_GAIN, 0, 0))
end

function ViewmodelController:setAiming(value: boolean)
	current.aiming = value
end

function ViewmodelController:getModel(): Model?
	return model
end

function ViewmodelController:isVisible(): boolean
	return not current.hidden and model ~= nil
end

-- Whether nothing of first person is on the screen at all, gun or no gun. For the hands with the medkit (HealHands).
function ViewmodelController:isHidden(): boolean
	return current.hidden
end

--[[
	Whether the camera has left first person — whatever put it there.

	Two things do. A player who is dead or spectating gets Classic and an unpinned
	zoom from CameraController so they can pull back and watch the team. And ANY
	screen with something to click calls FreeCursor.take, which sets Classic, a
	max zoom of 12 and a MIN zoom of 4 — Roblox forces first person below about a
	stud, so releasing the cursor means pushing the camera out, and there is no
	version of that which leaves the player looking down their own sights.

	The comment this replaces claimed the first was the only case. It was wrong
	about the second and the cost was on screen: opening the round-start loadout
	picker, the pause menu, the shop or the settings panel popped the camera to
	four studs behind the survivor and left the VIEWMODEL parented to it — a pair
	of arms and a gun the size of a car floating across the middle of the screen,
	because a viewmodel is built to be inches from a lens that is no longer there.

	Read off the camera rather than off a copy of either state list, so a third
	reason to leave first person is handled the day it is added.
]]
local function cameraIsThirdPerson(): boolean
	return player.CameraMode == Enum.CameraMode.Classic and player.CameraMaxZoomDistance > 1
end

-- ── the frame ───────────────────────────────────────────────────────────────

local function setHidden(hidden: boolean)
	if current.hidden == hidden then
		return
	end
	current.hidden = hidden
	if not model then
		return
	end
	if hidden then
		--[[ Reparented out rather than made transparent: an invisible viewmodel
		     is still a rendered viewmodel, and a downed survivor's frame budget
		     is being spent on the four zombies standing over them. ]]
		model.Parent = nil
	else
		model.Parent = Workspace.CurrentCamera
		GunMotion.settle()
	end
end

--[[ Whether the player's STATE says to hide it — dead, spectating, and the rest
     of HIDDEN_STATES. Kept apart from the camera's reason because they change on
     completely different signals: this one on an attribute, the camera's on any
     screen opening, and either alone is enough to hide. ]]
local hiddenByState = false

--[[ And a cutscene's: while the camera is flying round a helicopter, a rifle
     glued to the bottom of the screen would be glued to nothing. ]]
local hiddenByCinematic = false

local function applyHidden()
	setHidden(hiddenByState or hiddenByCinematic or cameraIsThirdPerson())
end

local function refreshHidden()
	--[[ Manning a turret hides the weapon for the same reason being pinned does:
	     it is not in your hands. You are behind a different gun, and a rifle
	     floating in the corner of the screen while you fire a turret is the model
	     telling you something untrue about what the trigger does. ]]
	hiddenByState = HIDDEN_STATES[Attributes.get(player, PA.State, STATE.Spectating)] == true
		or Attributes.get(player, PA.ManningTurret, false) == true
	applyHidden()
end

--[[ Down for a cutscene, back up after it. Defined here, below applyHidden,
     because a method above it would see no such local. ]]
function ViewmodelController:setCinematic(value: boolean)
	hiddenByCinematic = value == true
	applyHidden()
end

--[[
	The world gun on the LOCAL player's own character.

	CarryVisualService welds one to every survivor's hand so that teammates can
	see what each other are holding. That includes this player, whose own copy
	sits a couple of studs in front of a first-person camera — a second rifle,
	floating through the viewmodel.

	Roblox's own TransparencyController already fades the local character to
	nothing at first-person range and our model is a descendant of it, so this is
	belt and braces. It is worth the lines anyway: it is not documented behaviour
	that a welded Model under the character is cached by that controller, and the
	failure mode if it is not is the single most obvious visual bug this feature
	could have.

	Note this is NOT the same question as whether the viewmodel is hidden. A
	downed survivor's viewmodel goes away and their camera stays at their head,
	so keying off that would put their own pistol in their face for exactly as
	long as they were on the floor.

	LocalTransparencyModifier rather than Transparency, because Transparency
	replicates and would hide the gun for everybody else too.

	The TORCH on it goes with the model, for a different reason. This player has
	their own beam from the eye — see FlashlightController — and leaving their
	gun's lit as well would be two coincident lights, doubling their brightness
	and nobody else's. A client writing to a replicated instance changes only its
	own copy, so switching it off here takes it off for this player and leaves
	every teammate's view of it alone.
]]
local CARRIED_PREFIX = "FL_Carried"
--[[ CarryVisualService names its mounts CARRY_NAME .. mount, so the two models
     on a character are exactly these. The hands one is the only one the owner
     could ever see. ]]
local HANDS_MOUNT = CARRIED_PREFIX .. "Hands"

--[[
	── WHY THIS IS PER-MOUNT AND NOT ONE BOOLEAN ────────────────────────────────
	Hiding the world weapon is right because the VIEWMODEL replaces it. That is
	the entire justification, and it only holds when there is a viewmodel.

	A medkit is held, not wielded: WeaponController.activeWeaponId returns "" for
	the Health slot, so setWeapon(nil) destroys the viewmodel and builds nothing.
	The kit still goes into the hands mount as FL_CarriedHands — and this
	function, matching on the prefix alone, blanked it every frame. The player
	took a kit off the map, selected it, and saw an empty screen; their teammates
	saw it in their hands the whole time, because LocalTransparencyModifier is
	client-local. That is the whole of the reported "I can't see it".

	So the hands mount is hidden only when something is standing in for it. The
	BACK mount stays hidden unconditionally: the owner cannot see their own back,
	and letting it through would only give it a chance to clip the camera.
]]
--[[
	The parts of the carried mounts, and whether each one belongs to the hands.

	Flattened and cached because the write below has to happen EVERY frame (see
	`update`), and the obvious version of it — GetChildren on the character, then
	GetDescendants on each mount — allocates two or three tables per frame plus a
	class check per descendant, forever, to write two or three properties. That is
	garbage generated sixty times a second for a loop whose entire job is to be
	invisible.

	Rebuilt only when the character's shape actually changes, which is a respawn
	or a weapon swap, not a frame.
]]
type CarriedPart = { part: BasePart?, light: (Light | SurfaceGui)?, hands: boolean, thrown: boolean }

local carried: { CarriedPart } = {}
local carriedFor: Model? = nil
local carriedDirty = true

local function rebuildCarried(character: Model)
	table.clear(carried)
	carriedFor = character
	carriedDirty = false

	for _, child in character:GetChildren() do
		if not child:IsA("Model") or string.sub(child.Name, 1, #CARRIED_PREFIX) ~= CARRIED_PREFIX then
			continue
		end
		local hands = child.Name == HANDS_MOUNT
		local thrown = child == current.thrownMount
		for _, descendant in child:GetDescendants() do
			if descendant:IsA("BasePart") then
				table.insert(carried, { part = descendant, light = nil, hands = hands, thrown = thrown })
			elseif
				descendant:IsA("Light")
				-- The name on a plate is no part, and does not fade with the one it is on.
				or descendant:IsA("SurfaceGui") and not ModelFacing.isOwn(descendant.Parent)
			then
				table.insert(carried, { part = nil, light = descendant, hands = hands, thrown = thrown })
			end
		end
	end
end

--[[ Anything appearing under or leaving the character invalidates the list. One
     boolean, set from an event that fires on a respawn or a weapon swap; the
     rebuild itself happens on the next frame that needs it.

     Its own trove, cleaned at the top of every call, because this is re-armed on
     each respawn: adding to the module trove instead would leave a live pair of
     connections per life for the whole session, all setting the same boolean.
     That is the bug the jump-button Visible guard had. ]]
local carriedTrove = trove:add(Trove.new())

local function watchCarried(character: Model)
	carriedTrove:clean()
	carriedDirty = true
	carriedTrove:connect(character.DescendantAdded, function()
		carriedDirty = true
	end)
	carriedTrove:connect(character.DescendantRemoving, function()
		carriedDirty = true
	end)
end

--[[
	A bomb is thrown, on the frame of the press.

	With a gun up the off hand lets go for a moment, and the gun shows it: up, forward
	and over to one side. With the bomb itself in the hand there is no gun and no arm in
	the picture at all, only the bomb the server put there, so an arm is made for it. It
	comes over from beside the head, already on its way in its first frame, and the bomb is
	gone from the hand with it. The server's own bomb is in the air a round trip later.
]]
ViewmodelController.Throw = table.freeze({
	Seconds = 0.38,
	-- Where the hand is, off the camera: beside the head, out in front with the arm long, and down past the foot of the picture.
	From = Vector3.new(0.7, 0.3, -1.15),
	Over = Vector3.new(0.28, 0.36, -1.8),
	Down = Vector3.new(-0.2, -1.5, -1.3),
	-- How much of the time the arm is on its way out, and where it hangs from.
	Out = 0.34,
	Shoulder = Vector3.new(0.85, -1.45, 0.45),
	Across = 0.3,
	-- An arm at full stretch is longer than one that holds a gun, or its end hung in the picture.
	Longer = 1.5,
	GunDrop = 1.5,
})

-- `held`: it was the bomb they had in the hand, and not a medkit or a classic Tool.
function ViewmodelController:onThrow(held: boolean)
	current.inspectClock = -1
	if model then
		local speed, rotationSpeed = kickPosition.speed, kickRotation.speed
		kickPosition:impulse(Vector3.new(0.12, 0.16, -0.34) * speed * IMPULSE_GAIN)
		kickRotation:impulse(
			Vector3.new(math.rad(9), math.rad(-7), math.rad(12)) * rotationSpeed * IMPULSE_GAIN
		)
		return
	end
	if current.hidden then
		return
	end

	local character = player.Character
	if held then
		current.thrownMount = character and character:FindFirstChild(HANDS_MOUNT)
		current.thrownUntil = os.clock() + 1
		carriedDirty = true
	end

	if current.throwArm then
		current.throwArm:Destroy()
	end
	local arm = Instance.new("Model")
	arm.Name = "FL_ThrowArm"
	-- Laid with the hand at its pivot and the rest of the arm behind it, along +Z.
	arm.WorldPivot = CFrame.identity
	ViewmodelArms.build(
		arm,
		character,
		CFrame.identity,
		Vector3.zero,
		Vector3.zAxis,
		ViewmodelArms.RightChain,
		"Right Arm",
		ViewmodelController.Throw.Across
	)
	ViewmodelArms.release(character)
	local last: BasePart? = nil
	for _, part in arm:GetChildren() do
		if part:IsA("BasePart") and (not last or part.Position.Z > last.Position.Z) then
			last = part
		end
	end
	if last then
		-- Along the arm, whichever of its own sides that is.
		local way = last.CFrame:VectorToObjectSpace(Vector3.zAxis)
		local longer = ViewmodelController.Throw.Longer
		last.Size += way:Abs() * longer
		last.CFrame += Vector3.new(0, 0, longer * 0.5)
	end
	current.throwArm, current.throwAt = arm, os.clock()
	self:stepThrow(Workspace.CurrentCamera)
end

--[[ Where the arm is by now, and away with it once it is through. Answers how far down a gun that
     has come back to the hands is still to be held: it rises as the arm goes. ]]
function ViewmodelController:stepThrow(camera: Camera?): number
	local path, now = ViewmodelController.Throw, os.clock()
	if current.thrownMount and now >= current.thrownUntil then
		-- The server never took it, so it is in the hand still, and to be seen there.
		current.thrownMount = nil
		carriedDirty = true
	end
	local arm = current.throwArm
	if not arm then
		return 0
	end
	local share = (now - current.throwAt) / path.Seconds
	if share >= 1 or not camera or current.hidden then
		arm:Destroy()
		current.throwArm = nil
		return 0
	end
	local at
	if share < path.Out then
		-- Quick at once and slowing down, as an arm at the end of its reach does.
		at = path.From:Lerp(path.Over, 1 - (1 - share / path.Out) ^ 2)
	else
		at = path.Over:Lerp(path.Down, smoothstep((share - path.Out) / (1 - path.Out)))
	end
	arm:PivotTo(camera.CFrame * CFrame.lookAt(at, at * 2 - path.Shoulder))
	if arm.Parent ~= camera then
		arm.Parent = camera
	end
	return path.GunDrop * (1 - smoothstep(share))
end

local function hideOwnWorldWeapon(hidden: boolean)
	local character = player.Character
	if not character then
		return
	end
	if carriedDirty or carriedFor ~= character then
		rebuildCarried(character)
	end
	if #carried == 0 then
		return
	end

	--[[ Whether something is actually standing in for the hands mount, asked of
	     the viewmodel itself rather than inferred.

	     This read `current.weaponId ~= nil`, on the grounds that nil was "the
	     same condition that decided not to build a viewmodel". That stopped
	     being true when native tools arrived: they set weaponId and build no
	     viewmodel, so the inference now says something is standing in when
	     nothing is. `model` IS the stand-in, so asking it cannot drift from it —
	     which is what the old comment wanted and got by coincidence.

	     Same answer as before in both original cases: a wielded weapon has a
	     model, a held-not-wielded slot has neither. The BACK mount stays hidden
	     unconditionally, because the owner cannot see their own back. ]]
	local handsReplaced = model ~= nil

	for _, entry in carried do
		local hideThis = entry.thrown or (hidden and (handsReplaced or not entry.hands))
		local part = entry.part
		if part then
			if part.Parent then
				part.LocalTransparencyModifier = if hideThis then 1 else 0
			end
		else
			local light = entry.light
			if light and light.Parent then
				light.Enabled = not hideThis
			end
		end
	end
end

--[[
	── THE EYE THE PICTURE IS SEEN FROM ────────────────────────────────────────

	The gun is posed for the camera as it stands once Roblox and this game are through with it.
	Anything else that moves it after that, a script of the place or whoever is testing it, moves the
	eye and leaves the gun behind. That is what the pictures of the alpha 71 test show: the sights
	were computed onto the crosshair, and the eye was half a stud ahead of them and a hair higher,
	where the head is. A pistol's front sight stood two degrees under the crosshair for it, and
	as the head swayed the gun wandered to the left and right by itself.

	So before anything touches the camera in a new frame it is looked at once more: where it is then is
	where the last picture was seen from. How far that is from where the gun was posed is how far the
	gun has to go along in the next one. Its place alone: which way the player looks is theirs.

	It is nothing at all when nobody does that, and then it costs one comparison a frame. A step of more
	than Most is a cut to somewhere else and not an eye that leans.
]]
ViewmodelController.Eye = table.freeze({
	Least = 0.0005,
	Most = 1.5,
	-- How quickly it follows: nearly all of the way within a twentieth of a second.
	Follows = 45,
	-- For so many seconds before Studio's Output says so, once.
	Says = 3,
})

function ViewmodelController:watchEye(deltaTime: number)
	local camera = Workspace.CurrentCamera
	local off = Vector3.zero
	if camera and camera == current.posedCamera then
		off = current.posedAt:PointToObjectSpace(camera.CFrame.Position)
		if off.Magnitude < ViewmodelController.Eye.Least or off.Magnitude > ViewmodelController.Eye.Most then
			off = Vector3.zero
		end
	end
	current.posedCamera = nil
	if off == Vector3.zero and current.eye.Magnitude < ViewmodelController.Eye.Least then
		current.eye = off
		current.eyeSince = -1
		return
	end
	current.eye = current.eye:Lerp(off, 1 - math.exp(-ViewmodelController.Eye.Follows * deltaTime))
	local now = os.clock()
	if current.eyeSince < 0 then
		current.eyeSince = now
	elseif
		not current.eyeSaid
		and now - current.eyeSince > ViewmodelController.Eye.Says
		and RunService:IsStudio()
	then
		current.eyeSaid = true
		print(
			string.format(
				"[ViewmodelController] something moves the camera after the game has: %.2f to the right, %.2f up "
					.. "and %.2f ahead. The gun goes along with it.",
				off.X,
				off.Y,
				-off.Z
			)
		)
	end
end

local function update(deltaTime: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	local now = os.clock()

	if flashUntil > 0 and now >= flashUntil then
		flashUntil = 0
		if flash then
			flash:hide()
			flash.light.Enabled = false
		end
	end
	stepShells(now)
	stepMagazine(now)

	--[[
		The camera can leave first person without anything telling this module:
		FreeCursor is called by five different screens and reports to none of
		them. Polling the pair of properties is two reads, and both the writes
		below early-out when nothing changed.

		Order matters between these two. `applyHidden` reparents the viewmodel out
		of the camera, and hideOwnWorldWeapon is what puts the real gun back in
		the player's hands as it goes — running them the other way round leaves a
		frame with neither.
	]]
	local thirdPerson = cameraIsThirdPerson()

	--[[ Every frame, because Roblox's TransparencyController writes the same
	     property on the same parts and whoever writes last wins. Two or three
	     parts on one model; the cost is noise next to the pose below.

	     Except during a cutscene. The camera is out of the head, and
	     CutsceneController owns this character's transparency and its torch
	     for exactly as long as the cinematic flag is up: it shows your body
	     with its gun while you wait to board and hides all of it while your
	     stand-in runs. This runs after it (Camera + 3 against its Camera + 2),
	     so writing here emptied the hands it had shown and left a medkit
	     floating where the body it had hidden stood. It puts back what it
	     touched before it lowers the flag, and this takes over again on the
	     next frame. ]]
	if not hiddenByCinematic then
		hideOwnWorldWeapon(not thirdPerson)
	end
	applyHidden()
	local thrown = ViewmodelController:stepThrow(camera)

	if not model or current.hidden then
		return
	end

	--[[ Hit-stop is a shared clock. The camera owns it; the weapon reads it, so
	     the freeze lands on both at once. A camera that stops while the gun
	     keeps recovering reads as a dropped frame instead of as an impact. ]]
	if not cameraController then
		cameraController = Registry.find("CameraController")
	end
	local timeScale = if cameraController then cameraController:getTimeScale() else 1
	local dt = deltaTime * timeScale

	local definition = current.definition
	local pose = current.pose

	-- ADS. The same alpha the camera uses for its FOV pull, so the pose and the
	-- zoom arrive together instead of racing each other.
	if cameraController then
		current.aimAlpha = cameraController:getAimAlpha()
	else
		local aimTime = math.max(if definition then definition.aimTime else 0.2, 1e-3)
		local target = if current.aiming then 1 else 0
		current.aimAlpha += math.clamp((target - current.aimAlpha) * (dt / aimTime) * 4, -1, 1)
		current.aimAlpha = math.clamp(current.aimAlpha, 0, 1)
	end
	local aimAlpha = current.aimAlpha

	--[[ Sway is driven by how far the LOOK moved, not by the mouse, so it works
	     identically on a gamepad and on a touchscreen. The angles come from the
	     camera before its own recoil and shake are applied — otherwise the
	     weapon would sway in response to its own kick. ]]
	local yaw, pitch
	if cameraController then
		yaw, pitch = cameraController:getLookAngles()
	else
		local look = camera.CFrame.LookVector
		yaw = math.atan2(-look.X, -look.Z)
		pitch = math.asin(math.clamp(look.Y, -1, 1))
	end

	local deltaYaw = yaw - current.lastYaw
	-- Unwrap: crossing the -pi/pi seam must not read as a full-speed spin.
	if deltaYaw > math.pi then
		deltaYaw -= math.pi * 2
	elseif deltaYaw < -math.pi then
		deltaYaw += math.pi * 2
	end
	local deltaPitch = pitch - current.lastPitch
	current.lastYaw = yaw
	current.lastPitch = pitch

	local swayScale = 1 - aimAlpha * (1 - SWAY_AIM_SCALE)
	swayPosition.target = Vector3.new(
		math.clamp(-deltaYaw * SWAY_POSITION_GAIN, -SWAY_MAX, SWAY_MAX) * swayScale,
		math.clamp(-deltaPitch * SWAY_POSITION_GAIN, -SWAY_MAX, SWAY_MAX) * swayScale,
		0
	)
	swayRotation.target = Vector3.new(
		math.clamp(deltaPitch * SWAY_ROTATION_GAIN, -SWAY_MAX, SWAY_MAX) * swayScale,
		math.clamp(deltaYaw * SWAY_ROTATION_GAIN, -SWAY_MAX, SWAY_MAX) * swayScale,
		math.clamp(deltaYaw * SWAY_ROTATION_GAIN * 1.6, -SWAY_MAX, SWAY_MAX) * swayScale
	)

	local swayOffset = swayPosition:update(dt)
	local swayAngles = swayRotation:update(dt)

	-- Bob, from actual planar speed rather than from the input axis, so being
	-- dragged by a Smoker bobs the weapon exactly as walking does.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local speed = 0
	if root and root:IsA("BasePart") then
		local velocity = root.AssemblyLinearVelocity
		speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	end

	local slid = if cameraController then cameraController:getSlideAlpha() else 0
	-- Nobody is taking steps in a slide, however fast it goes.
	local bobTarget = math.clamp(speed / GameConfig.Survivor.SprintSpeed, 0, 1) * (1 - slid)
	current.bobAmount += (bobTarget - current.bobAmount) * math.min(dt * BOB_SMOOTHING, 1)
	current.bobPhase += speed * BOB_FREQUENCY * dt

	local bobScale = current.bobAmount * (1 - aimAlpha * (1 - BOB_AIM_SCALE))
	local bobX = math.sin(current.bobPhase) * BOB_HORIZONTAL * bobScale
	local bobY = -math.abs(math.sin(current.bobPhase * 2)) * BOB_VERTICAL * bobScale
	local bobRoll = math.sin(current.bobPhase) * BOB_ROLL * bobScale

	local kickOffset = kickPosition:update(dt)
	local kickAngles = kickRotation:update(dt)

	--[[
		The inspect, as a trapezoid: rise, hold, return. See the INSPECT_ block.

		Cancelled rather than paused by anything that needs the weapon, and
		cancelling is only clearing the clock — the alpha then falls through the
		return half on the next frames, so the gun comes back down instead of
		snapping. Aiming is the one that matters: the aim pose is solved around the
		model's sight, and an inspect still blended into it would put the sight
		somewhere the crosshair is not.
	]]
	local inspectAlpha = 0
	local inspectTurn = 0
	if current.inspectClock >= 0 then
		if current.aiming or current.reloading or current.hidden then
			current.inspectClock = -1
		else
			current.inspectClock += dt
			local t = current.inspectClock / INSPECT_SECONDS
			if t >= 1 then
				current.inspectClock = -1
			else
				if t < INSPECT_IN then
					inspectAlpha = smoothstep(t / INSPECT_IN)
				elseif t > 1 - INSPECT_OUT then
					inspectAlpha = smoothstep((1 - t) / INSPECT_OUT)
				else
					inspectAlpha = 1
				end
				inspectTurn = math.sin(t * math.pi) * INSPECT_TURN
			end
		end
	end
	--[[ Aim wins outright. The cancel above already covers the steady state; this
	     covers the single frame between the aim beginning and the cancel, which is
	     the frame the sight would visibly jump on. ]]
	local inspectScale = inspectAlpha * (1 - aimAlpha)

	--[[ The reload lean, eased both ways so a cancelled reload settles rather
	     than snapping. See the RELOAD_ block. ]]
	local wantedRoll = if current.reloading then 1 else 0
	current.reloadRoll += (wantedRoll - current.reloadRoll) * math.min(dt / RELOAD_SECONDS, 1)
	local reloadScale = current.reloadRoll * (if GunMotion.sinks() then 1 else 1 - aimAlpha)
	local slideScale = slid * (1 - aimAlpha) * (1 - reloadScale)

	--[[ Push the pose out by however much the frame narrowed. Same direction from
	     the camera, so the weapon does not move on screen; further away, so it
	     keeps the size it has from the hip instead of being magnified into a wall
	     by an M1A EBR's 34-degree pull. Floored at 1 because a WIDER frame
	     dragging the weapon toward the near plane is not an improvement, and
	     ceilinged because a cinematic that pulls the camera to a few degrees is
	     not a reason to park the weapon thirty studs down the corridor. ]]
	local fovScale =
		math.clamp(POSE_FOV_TAN / math.tan(math.rad(camera.FieldOfView) * 0.5), 1, MAX_FOV_COMPENSATION)

	local tilt = pose.tilt * (1 - aimAlpha)
	local rotation = CFrame.Angles(
		swayAngles.X + kickAngles.X,
		swayAngles.Y + kickAngles.Y,
		tilt + bobRoll + swayAngles.Z + kickAngles.Z
	)
	--[[ Composed on the RIGHT, so the inspect turns the weapon about its own axes
	     rather than about the camera's. Multiplied the other way round a gun being
	     inspected while the player turns would swing out of frame. ]]
	if inspectScale > 0 then
		rotation = rotation
			* CFrame.Angles(
				INSPECT_PITCH * inspectScale,
				(INSPECT_YAW + inspectTurn) * inspectScale,
				INSPECT_ROLL * inspectScale
			)
	end
	--[[ Composed on the right like the inspect, so the roll is about the weapon's
	     own long axis rather than about the camera's. ]]
	local reloadPlace = RELOAD_DROP * reloadScale
	if reloadScale > 0 then
		local turn = CFrame.Angles(RELOAD_PITCH * reloadScale, 0, RELOAD_ROLL * reloadScale)
		if GunMotion.reloads() then
			turn, reloadPlace = GunMotion.lean(reloadScale)
		end
		rotation = rotation * turn
	end
	if slideScale > 0 then
		rotation = rotation * CFrame.Angles(0, 0, SLIDE_ROLL * slideScale)
	end

	local aimRest = pose.aim * math.min(fovScale, pose.most or fovScale)
	--[[ Solve the aim pose around the model's own sight rather than around its
	     pivot: the point the player is looking through is the one that has to sit
	     on the centre line, and on a scoped model those are nowhere near each
	     other. Rotated by the same angles the model is about to be posed with, so
	     the alignment survives sway, bob and kick instead of only holding still.

	     The pose gives the sight its distance from the eye and nothing else. Its
	     height is for a gun with no sight, whose hand goes that far under the
	     centre: kept here, it held the sight itself some 16 degrees under the crosshair. ]]
	local sightOffset = current.sightOffset
	if sightOffset then
		aimRest = Vector3.new(0, 0, aimRest.Z) - rotation:VectorToWorldSpace(sightOffset)
	end
	--[[ A pair is centred on the pair, not on one of its guns. Applied to the
	     AIM pose only: from the hip the weapon is deliberately off to one side
	     and shifting it there would just move the problem. See dual.centreShift. ]]
	if dual.centreShift ~= 0 then
		aimRest += rotation:VectorToWorldSpace(Vector3.new(dual.centreShift, 0, 0))
	end

	--[[ And from the hip, for a player who has chosen another view than the poses
	     were drawn for: further off in a narrow one, nearer in a wide one, so the gun
	     keeps its size and its corner (VIEW_SHARE). In depth alone, because it is the
	     frame that changed and not the gun that moved: pushed along its own line it
	     would be the right size and off the bottom of the screen.

	     The kick and the lean come in as far as the gun has, and none of it by the
	     time it is aimed. It goes by the CHOSEN view, so a sprint still widens past the
	     gun. leastDepth is the lens's own limit. ]]
	local chosen = if cameraController then cameraController:getFieldOfView() else POSE_FOV
	local hipDepth =
		math.max((POSE_FOV_TAN / math.tan(math.rad(chosen) * 0.5)) ^ VIEW_SHARE, current.leastDepth)
	local offset = (
		pose.hip:Lerp(aimRest, aimAlpha)
		+ swayOffset
		+ kickOffset
		+ Vector3.new(bobX, bobY, 0)
		+ INSPECT_OFFSET * inspectScale
		+ reloadPlace
		+ SLIDE_OFFSET * slideScale
	) * Vector3.new(1, 1, hipDepth + (1 - hipDepth) * aimAlpha)

	--[[ With the eye at its scope (UI/ScopeView) the gun is not to be seen: it goes down out of the picture,
	     further in a wide view, which shows more of what is below. Not hidden: its bolt is worked and
	     heard all the same, and a shot is drawn from its muzzle, which is then where it belongs, under
	     the glass. ]]
	local crosshair = Registry.find("CrosshairController")
	local atScope = if crosshair then crosshair:getScope() else 0
	if atScope > 0 then
		offset -= Vector3.new(0, 4.4 / fovScale * atScope, 0)
	end

	if thrown > 0 then
		offset -= Vector3.new(0, thrown, 0)
	end

	-- For where the eye will be by the time this is seen: see watchEye.
	model:PivotTo(camera.CFrame * CFrame.new(offset + current.eye) * rotation)
	current.posedCamera, current.posedAt = camera, camera.CFrame
	GunMotion.glow(
		model,
		definition,
		aimAlpha,
		crosshair ~= nil and crosshair:drawsDot(),
		current.reloading or inspectScale > 0 or thrown > 0
	)

	-- What moves on the gun itself, once the gun is where it is.
	local weapon = if GunMotion.isOn() then Registry.find("WeaponController") else nil
	if weapon then
		local ammo, reserve = weapon:getAmmo()
		local progress, tail = weapon:getReloadProgress()
		local events, fallen = GunMotion.step(model, dt, ammo, progress, tail, reserve)
		if fallen then
			local mouth = GunMotion.breech(model)
			for _, beside in fallen do
				ejectShell(beside, mouth)
			end
			current.spent = 0
		end
		if events then
			for _, event in events do
				if event == "Shut" then
					ViewmodelController:onPump()
				elseif event == "Hull" then
					ejectShell(nil, GunMotion.port(model))
				end
				weapon:onGunMoved(event)
			end
		end
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function ViewmodelController:init()
	trove:connect(player:GetAttributeChangedSignal(PA.State), refreshHidden)
	trove:connect(player:GetAttributeChangedSignal(PA.ManningTurret), refreshHidden)

	--[[ The camera instance is replaced on respawn and on some death cameras. A
	     viewmodel parented to the old one renders nowhere, which looks exactly
	     like the model failing to load. ]]
	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), function()
		if model and not current.hidden and Workspace.CurrentCamera then
			model.Parent = Workspace.CurrentCamera
		end
	end)

	adoptMuzzleScale()
	trove:add(Device.changed:connect(adoptMuzzleScale))
end

function ViewmodelController:start()
	refreshHidden()

	--[[ The arms are clones of the avatar, so a respawn invalidates them: the
	     character they came from no longer exists. Rebuilding the weapon is the
	     simplest correct answer and costs one model swap on a respawn, which is
	     already the most expensive frame in the round.

	     Waiting on the parts matters as much as the event does. CharacterAdded
	     fires before limbs replicate, and building at that instant would clone
	     nothing and fall through to the plain fallback hands for the rest of the
	     life — so this waits for an arm to actually exist first. ]]
	if player.Character then
		watchCarried(player.Character)
	end

	trove:connect(player.CharacterAdded, function(character)
		watchCarried(character)
		task.spawn(function()
			local arm = character:WaitForChild("RightHand", 5) or character:WaitForChild("Right Arm", 5)
			if not arm then
				return
			end
			local weaponId, definition = current.weaponId, current.definition
			if weaponId and model then
				current.weaponId = nil
				ViewmodelController:setWeapon(weaponId, definition, current.text, current.tag)
			end
		end)
	end)

	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, update)
	-- Before whatever else happens in a frame. CameraController takes its own offsets back off next.
	RunService:BindToRenderStep(
		RENDER_NAME .. "_Eye",
		Enum.RenderPriority.First.Value,
		function(deltaTime: number)
			ViewmodelController:watchEye(deltaTime)
		end
	)
	trove:add(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
		RunService:UnbindFromRenderStep(RENDER_NAME .. "_Eye")
	end)
end

function ViewmodelController:destroy()
	destroyModel()
	trove:destroy()
end

Registry.register("ViewmodelController", ViewmodelController)

return ViewmodelController
