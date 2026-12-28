--!nonstrict
--[[
	CameraController — the camera, every frame, and everything that hits it.

	Four jobs, in the order they compose onto the frame:

	  1. FIELD OF VIEW   the player's own (SETTINGS), pulling in by the weapon's
	                     zoom over definition.aimTime
	  2. RECOIL          ShotPattern's kick, through a spring, recovering at
	                     definition.recoilRecovery so the pattern is learnable
	  3. SHAKE           trauma-based, driven by definition.shakeMagnitude and
	                     shakeRoughness, plus the CameraImpulse remote
	  4. HIT-STOP        a brief freeze on a kill, per GoreConfig.HitStop

	── WHY THIS SITS ON TOP OF THE DEFAULT CAMERA ──────────────────────────────
	The camera stays CameraType.Custom with CameraMode.LockFirstPerson, and this
	controller runs one render-step binding immediately AFTER Roblox's own camera
	script and post-multiplies its output. Roblox's camera already does mouse,
	gamepad and touch look, character rotation, sensitivity settings and
	accessibility options correctly, and reimplementing all of that to gain
	nothing but ownership would be a large amount of code and several regressions.

	The two sensitivities this game adds to Roblox's, while aiming and for a
	thumb, keep to that: Roblox makes the turn, and scaleLook leaves a share of it.
	So does AIM HELP, for a thumb and a stick: the turn is a third slower while the
	crosshair is over a zombie (seesZombie). It takes from a turn the player makes and
	never makes one, so a view nobody is turning stands still whatever walks past it.

	Everything this controller adds is an offset from that base, so the shot
	direction WeaponController reads off the camera already includes the recoil
	— the kick genuinely moves your aim, and the spring genuinely gives it back.

	── HIT-STOP ────────────────────────────────────────────────────────────────
	The cheapest trick in the satisfaction toolbox: freeze for two frames on a
	kill and the kill lands physically instead of merely resolving. A client
	cannot change global time, so this scales the CAMERA's own clock instead —
	every spring, the shake, the aim transition and (via getTimeScale) the
	viewmodel all step at GoreConfig.HitStop.TimeScale, and the camera CFrame is
	blended toward its previous value by the same factor. The player's look input
	still registers at 6% speed, which is why it reads as impact rather than as
	a dropped frame.

	The freeze belongs to the player who earned it. GoreService already decides
	that and puts the attacker in the GoreEvent payload; nothing here freezes on
	a teammate's kill.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	Two render-step bindings: the update after Roblox's camera, and a tiny undo
	step just before it (see start). No per-shot instances, no allocation in the
	frame beyond the CFrames the composition needs.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GoreConfig = require(Shared.Config.GoreConfig)
local Registry = require(Shared.Util.Registry)
local Rivals = require(Shared.Util.Rivals)
local Remotes = require(Shared.Net.Remotes)
local ShotPattern = require(Shared.Util.ShotPattern)
local Spring = require(Shared.Util.Spring)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)
local Trove = require(Shared.Util.Trove)

--[[ For one question only: is a screen with buttons on it currently holding the
     mouse. See applyCameraMode. FreeCursor reaches back the other way through
     the Registry rather than a require, so this stays one-directional. ]]
local FreeCursor = require(script.Parent.Parent.UI.FreeCursor)
-- The same shots, kills and blows, for the hand instead of the eye.
local Rumble = require(script.Parent.Rumble)
-- And whether the player has asked for less motion, which the sprint's widening is.
local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local PA = Attributes.Player
local STATE = Enums.SurvivorState
local HITSTOP = GoreConfig.HitStop

-- One past Roblox's own camera update, so we post-multiply the CFrame it just
-- wrote rather than fighting it for the property.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1
--[[ Just BEFORE Roblox's camera: see undoOffsets. ]]
local UNDO_PRIORITY = Enum.RenderPriority.Camera.Value - 1
local RENDER_NAME = "FL_Camera"

-- Roblox's default field of view. Every aimFov in WeaponConfig is expressed
-- against this, so it is the one number the config does not carry.
local HIP_FOV = 70
local HIP_TAN = math.tan(math.rad(HIP_FOV) * 0.5)
--[[ What FIELD OF VIEW runs between (SettingsConfig's row has the same two, and
     says why it stops at 60). Held here as well for anything else that asks. ]]
local MIN_FOV = 60
local MAX_FOV = 90
-- Sprinting widens the frame slightly. Small enough to read as speed rather
-- than as a zoom, and it is the only feedback a sprint key has in this build.
local SPRINT_FOV_BONUS = 4
local SPRINT_FOV_SPEED = 6
--[[ How much faster than a walk the body has to be moving for a sprint to count
     as one. The server's own margin (SurvivorService's SPRINT_DETECT_MARGIN), and
     even the heaviest gun runs three studs a second clear of it. ]]
local SPRINT_MOVING = GameConfig.Survivor.NormalWalkSpeed + 1.5

--[[ scaleLook's limits. Roblox stops the view this far up and down, and goes on
     from wherever it finds the camera, so a scaled turn has to stop there too.
     And past LOOK_JUMP in one frame there is no telling which way round the view
     went, so that frame is left as Roblox made it. It is not a smaller number,
     because hands are quick: a thumb turns the view a degree for each point it
     moves, and turning on a zombie moves it a hundred of them in one frame of a
     busy fight. ]]
local LOOK_PITCH_LIMIT = math.rad(80)
local LOOK_JUMP = math.rad(170)

--[[ AIM HELP. How much of a turn is left over a zombie, how far off one may be, and how near
     the crosshair has to be to it: 2.5 degrees either side of the line down its middle, or
     the trunk itself where that is wider, which it is up close. Not the whole of its width
     there: three of them at arm's length fill the screen, and turning away from them would
     be slow at the one moment it has to be quick. Looked for ten times a second, and eased
     both ways, so that it is never felt as a step. Of the ones that near the middle, only so
     many are asked whether a wall is in the way. ]]
local AIM_HELP = table.freeze({
	Share = 0.65,
	Reach = 90,
	Cone = math.tan(math.rad(2.5)),
	Trunk = 0.5,
	Every = 0.1,
	Ease = 9,
	Rays = 4,
})

--[[ How far the view drops when crouched, and how fast it gets there. Fast
     enough to feel like ducking, slow enough not to read as a teleport. ]]
local CROUCH_DROP = GameConfig.Survivor.CrouchCameraDrop
local CROUCH_SPEED = 9
--[[ A slide goes lower than that, and there sooner: 0.15 seconds of a slide's 0.9.
     Leaning over and opening up are what makes it one, and both are only for show, so
     REDUCE MOTION takes them. Down the sights a third of the lean is left. ]]
local SLIDE = GameConfig.Slide
local SLIDE_SPEED = 16
local SLIDE_AIM_LEAN = 0.35

--[[ Peak displacement of a spring kicked with velocity v0 is v0/(w*e), so
     pre-multiplying an impulse by w*e makes the config number the actual peak.
     recoilVertical: 1.15 degrees means the camera rises 1.15 degrees. ]]
local IMPULSE_GAIN = math.exp(1)
local RECOIL_DAMPING = 0.78 -- a little overshoot; a dead-flat return reads as a script

--[[ The two halves of the recoil contract. See GameConfig.Recoil: the first
     scales the kick the camera takes, the second decides how much of that kick
     the bullets inherit. ]]
local RECOIL_VIEW_SCALE = GameConfig.Recoil.ViewScale
local RECOIL_AIM_FOLLOW = GameConfig.Recoil.AimFollow
--[[ Floored at one degree so a config typo of 0 cannot divide the headroom
     calculation by nothing and hand every shot an infinite kick. ]]
local RECOIL_MAX_CLIMB = math.max(GameConfig.Recoil.MaxClimbDegrees, 1)
--[[ Where the ceiling starts having an opinion. Below this the impulse is
     untouched; see addRecoil for why a cap without a knee is a tuning knob
     wearing a limit's name. ]]
local RECOIL_KNEE = RECOIL_MAX_CLIMB * GameConfig.Recoil.ClimbKnee

-- Trauma is normalised 0-1 and shakes by its square, so small hits barely
-- register and a Tank landing on you fills the frame. shakeMagnitude decides
-- how much trauma one shot adds; shakeRoughness decides how fast it rattles.
local TRAUMA_PER_MAGNITUDE = 0.12
local TRAUMA_DECAY = 1.6
local MAX_SHAKE_DEGREES = 3.2
local MAX_SHAKE_ROLL_DEGREES = 2.0
local MAX_SHAKE_STUDS = 0.16
local DEFAULT_ROUGHNESS = 10

-- CameraImpulse carries its own decay, which becomes these springs' speed.
local IMPULSE_DAMPING = 0.7
local DEFAULT_IMPULSE_DECAY = 8

--[[ On the floor. The camera drops to roughly a lying survivor's eye line,
     rolls, and stops being able to look behind itself — a downed player is
     supposed to be able to see the teammate who is coming, and nothing else. ]]
local INCAP_DROP = 2.6
local INCAP_ROLL = math.rad(14)
local INCAP_YAW_LIMIT = math.rad(95)
local INCAP_PITCH_UP = math.rad(35)
local INCAP_PITCH_DOWN = math.rad(-55)
local INCAP_BLEND_SPEED = 4

local DOWNED_STATES: { [string]: boolean } = {
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
}

--[[ Pinned by a Hunter that floor-pins (SurvivorPoseConfig.Hunter.FloorPin;
     Specials/Hunter on the server). Every other client draws this survivor flat
     on their back with the Hunter crouched on their chest, so their own view
     goes where that body's eyes are: down near the floor and back over their
     head, looking up past their chest at the thing on it. The numbers are the
     Hunter block's View* fields, in studs for a standard-height body. ]]
local HUNTER_VIEW = SurvivorPoseConfig.Hunter

--[[ How high that lying head's eyes are, in studs above the floor for a
     standard-height body (times standHeight / 3 for any other): the HunterPin
     pose's head as PoseRig lays it, at Head * (0, 0.1, -0.45), is 1.215 up on
     the R15 block rig and 1.201 on the R6 one, and 2.55 behind the root, which
     is ViewBack. The eye goes to this height from wherever the standing eye
     is. The fixed ViewDrop it replaces met the head only at standard height:
     the standing eye does not scale with the body (the PlayerModule puts it
     1.5 over the root, plus half of any growth in the root part's height),
     so the old drop left a short avatar's view above its head and a tall
     one's below it. ]]
local HUNTER_VIEW_EYE = 1.21

--[[ The low view's safety ray, from the standing eye to the lying one: it stops
     the camera ViewClearance short of a wall behind the survivor or a step
     under them instead of putting it through. That clearance is measured
     ALONG the ray, which runs about 50 degrees below level, so a wall straight
     behind ends up about 0.19 studs from the eye at any height. Cast as a
     survivor's body would collide, and only against collidable things, so a
     trigger volume or a puzzle zone never pulls the view up. One params object
     and one list, refilled only when the body or the horde folder changes:
     this runs every frame of a pin, and the frame is meant to allocate nothing
     but CFrames. ]]
local pinViewParams = RaycastParams.new()
pinViewParams.FilterType = Enum.RaycastFilterType.Exclude
pinViewParams.CollisionGroup = "Survivor"
pinViewParams.RespectCanCollide = true
pinViewParams.IgnoreWater = true
local pinViewIgnore: { Instance } = {}

--[[ How far back the camera sits while a player is driving a turret. See the
     ManningTurret branch in applyCameraMode. ]]
local TURRET_ZOOM_MIN = 7
local TURRET_ZOOM_MAX = 18
-- Closer in than this and Roblox has a wall behind the gunner. A little under the near
-- limit, because its zoom comes to rest there from below.
local TURRET_ZOOM_WALLED = TURRET_ZOOM_MIN - 0.1

local NO_CHARACTER_STATES: { [string]: boolean } = {
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
}

local CameraController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

-- (pitch, yaw) in degrees. Vector2 rather than two springs so one impulse is
-- one call and the two axes can never desynchronise.
local recoil = Spring.new(Vector2.zero, 9, RECOIL_DAMPING)
local impulsePosition = Spring.new(Vector3.zero, DEFAULT_IMPULSE_DECAY, IMPULSE_DAMPING)
local impulseRotation = Spring.new(Vector3.zero, DEFAULT_IMPULSE_DECAY, IMPULSE_DAMPING)

local state = {
	definition = nil :: any,
	aiming = false,
	aimAlpha = 0, -- raw 0-1 ramp
	aimEased = 0, -- smoothstepped; this is what the FOV and the viewmodel use
	fov = HIP_FOV, -- the player's FIELD OF VIEW, from the hip
	aimSensitivity = 1, -- the player's own, and what scaleLook does with them
	touchSensitivity = 1,
	-- AIM HELP: whether it is on, whether there is a zombie under the crosshair, when that was asked, and it eased.
	aimHelp = true,
	overZombie = false,
	lookedAt = 0,
	slowed = 0,
	--[[ The camera as Roblox was handed it this frame, so that what it did with
	     it can be told from where it was. ]]
	beforeLook = nil :: CFrame?,
	--[[ A body has just arrived, and Roblox is about to turn the view to the way it
	     faces. Whatever that comes to, no hand did it. ]]
	newBody = false,
	sprintAlpha = 0,
	low = 0, -- studs the view is down, crouched or sliding

	slideAlpha = 0, -- eased 0-1; the gun goes by it as well
	slideLean = 0, -- eased, -1 to 1
	slideWiden = 0, -- eased 0-1, and it goes as the speed does

	trauma = 0,
	roughness = DEFAULT_ROUGHNESS,

	hitStopUntil = 0,
	hitStopScale = HITSTOP.TimeScale,

	lookYaw = 0,
	lookPitch = 0,
	baseCFrame = CFrame.identity,
	--[[ Where the shot goes: base plus the aim's share of the recoil, and nothing
	     else. Written every frame by the render step, read by WeaponController
	     and by the crosshair. ]]
	aimCFrame = CFrame.identity,
	lastCFrame = CFrame.identity,
	--[[ What this controller added on top of Roblox's camera last frame, in
	     the base's own space, and the CFrame it wrote. See undoOffsets. ]]
	applied = CFrame.identity,
	written = nil :: CFrame?,

	downed = 0, -- eased 0-1 blend into the incapacitated camera
	downedAnchor = 0, -- yaw the look cone is clamped around
	anchored = false,
	survivorState = STATE.Spectating,

	hunterView = 0, -- eased 0-1 blend into the floor-pinned camera
	hunterLogged = false, -- the Studio line for this pin has been printed

	-- The message wheel has the mouse, and the angle the view is kept at. See holdLook.
	holdingLook = false,
	heldLook = nil :: CFrame?,
}

local inputController: any = nil
local slideController: any = nil

--[[ Whether the camera may shake: SCREEN SHAKE on, and REDUCE MOTION off. See
     setShakeEnabled for why recoil is not part of it. ]]
local shakeEnabled = true

local function wrapAngle(angle: number): number
	if angle > math.pi then
		return angle - math.pi * 2
	elseif angle < -math.pi then
		return angle + math.pi * 2
	end
	return angle
end

-- ── what the weapon pushes in ───────────────────────────────────────────────

--[[ Called on every weapon swap. Recoil is reset rather than left to settle:
     carrying a Magnum's kick into a pistol would look like the game glitched. ]]
function CameraController:setWeapon(definition: any)
	state.definition = definition
	if definition then
		recoil.speed = math.max(definition.recoilRecovery, 1)
		state.roughness = math.max(definition.shakeRoughness, 1)
	else
		recoil.speed = 9
		state.roughness = DEFAULT_ROUGHNESS
	end
	recoil:reset(Vector2.zero)
end

function CameraController:setAiming(value: boolean)
	state.aiming = value
end

--[[ Degrees of kick. Vertical is up, horizontal is signed. Scaled so the number
     in WeaponConfig is the peak the camera actually reaches. ]]
--[[
	One shot's worth of kick, against a ceiling.

	The pattern in ShotPattern shapes each shot; this bounds the TOTAL. It is a
	BACKSTOP rather than the mechanism, and GameConfig.Recoil.MaxClimbDegrees
	carries the measurement that says so — the spring reaches equilibrium within
	about ten shots on every weapon in the roster, so the runaway this looks like
	it is preventing does not actually occur today. What it prevents is a future
	weapon whose recoilRecovery is slow enough that it would.

	── HEADROOM, NOT A CLAMP ───────────────────────────────────────────────────
	The vertical impulse is scaled by how much of the ceiling is left rather than
	being cut off at it. A hard clamp stops the camera dead at a fixed angle,
	which reads as hitting a wall; easing into the limit reads as the gun running
	out of room, which is the thing being modelled.

	Horizontal is deliberately NOT capped. The ceiling exists because vertical
	climb leaves the target; a sideways sweep does not, and bounding it would
	take away the one part of a long spray that is supposed to still be moving.
]]
function CameraController:addRecoil(vertical: number, horizontal: number)
	local gain = recoil.speed * IMPULSE_GAIN * RECOIL_VIEW_SCALE

	--[[ X is the vertical axis of this spring — see the impulse below, which has
	     always packed them in that order. Only climb counts against the ceiling:
	     recoil that has already recovered below zero is headroom, not debt. ]]
	local climbed = math.max(recoil.position.X, 0)

	--[[
		Nothing at all until the KNEE, then easing to nothing at the ceiling.

		Scaling from zero climb — which is the obvious way to write this — makes
		the cap a tuning knob on every shot rather than a limit: at half the
		ceiling it is already halving the kick, so the number quietly reshapes
		normal play instead of catching the case it was added for. Measured, that
		took another 22% off weapons that were never near the limit.

		With a knee it does what it claims. Below 70% of the ceiling the impulse
		is untouched and the settle curve in ShotPattern is the only thing
		shaping the burst; above it, the last stretch eases shut. Today nothing in
		the roster reaches the knee, which is exactly what a backstop looks like
		when nothing is broken.
	]]
	local headroom = 1
	if climbed > RECOIL_KNEE then
		headroom = math.clamp((RECOIL_MAX_CLIMB - climbed) / (RECOIL_MAX_CLIMB - RECOIL_KNEE), 0, 1)
	end

	recoil:impulse(Vector2.new(vertical * gain * headroom, horizontal * gain))
end

--[[ Adds camera trauma, 0-1. Shake is trauma squared, so two small hits are
     much quieter than one big one — which is what stops a horde of Commons from
     turning the screen into static. ]]
function CameraController:addTrauma(amount: number)
	if not shakeEnabled then
		return
	end
	state.trauma = math.clamp(state.trauma + amount, 0, 1)
end

--[[
	Whether the camera may shake at all. SettingsController decides, from SCREEN
	SHAKE and REDUCE MOTION together: the second says "no shakes" in so many words,
	and for as long as it was told only to the interface the view went on jolting.

	Turns off trauma and world impulses — the two things that move the camera
	WITHOUT the player asking. Recoil is deliberately untouched: it is the gun
	pushing the aim, it is something the player is doing and has to counter, and
	a game where the recoil setting is optional is a game with two balances.

	Motion sickness is the reason this exists, so it also drops whatever shake is
	already running rather than letting it decay.
]]
function CameraController:setShakeEnabled(value: boolean)
	shakeEnabled = value ~= false
	if not shakeEnabled then
		state.trauma = 0
		impulsePosition:reset(Vector3.zero)
		impulseRotation:reset(Vector3.zero)
	end
end

function CameraController:isShakeEnabled(): boolean
	return shakeEnabled
end

--[[ FIELD OF VIEW: how wide the view is from the hip, in degrees up and down. How
     far a weapon zooms goes with it (zoomedFov). This controller stays the only
     thing that writes the camera's, but for the escape film, which has lenses of
     its own and puts back the one it found. ]]
function CameraController:setFieldOfView(degrees: number)
	state.fov = math.clamp(degrees, MIN_FOV, MAX_FOV)
end

function CameraController:getFieldOfView(): number
	return state.fov
end

--[[ AIM SENSITIVITY and LOOK SENSITIVITY: what share of Roblox's own turn is
     kept, while aiming and on a touch screen. See scaleLook. ]]
function CameraController:setAimSensitivity(share: number)
	state.aimSensitivity = share
end

function CameraController:setTouchSensitivity(share: number)
	state.touchSensitivity = share
end

-- AIM HELP, on or off. See seesZombie.
function CameraController:setAimHelp(value: boolean)
	state.aimHelp = value
end

-- How slow AIM HELP has the view just now: 0 not at all, 1 as slow as it gets.
function CameraController:getSlowed(): number
	return state.slowed
end

--[[
	One shot's worth of camera. The recoil comes from ShotPattern with the shot's
	own seed and index, so the vertical climb is consistent enough to counter and
	the horizontal is symmetric noise that cannot simply be pre-aimed.
]]
function CameraController:onWeaponFired(definition: any, seed: number, shotIndex: number)
	if not definition then
		return
	end
	if definition.recoilVertical > 0 or definition.recoilHorizontal > 0 then
		local vertical, horizontal = ShotPattern.generateRecoil(
			seed,
			shotIndex,
			definition.recoilVertical,
			definition.recoilHorizontal
		)
		self:addRecoil(vertical, horizontal)
	end
	self:addTrauma(definition.shakeMagnitude * TRAUMA_PER_MAGNITUDE)
	state.roughness = math.max(definition.shakeRoughness, 1)
	-- A blade comes this way as well, and nothing goes off in the hand that swings one.
	if definition.fireMode ~= "Melee" then
		Rumble.shot(definition)
	end
end

--[[
	The CameraImpulse remote: explosions, Tank swings, Charger slams, being
	freed from a pin. `rotation` is degrees, `position` is studs, `decay` becomes
	the spring's speed so a heavy hit can settle slowly and a shove snaps back.
]]
function CameraController:impulse(position: Vector3?, rotation: Vector3?, decay: number?)
	if not shakeEnabled then
		return
	end
	local speed = math.max(decay or DEFAULT_IMPULSE_DECAY, 1)
	if position then
		impulsePosition.speed = speed
		impulsePosition:impulse(position * (speed * IMPULSE_GAIN))
	end
	if rotation then
		impulseRotation.speed = speed
		impulseRotation:impulse(rotation * (speed * IMPULSE_GAIN))
	end
end

-- ── hit-stop ────────────────────────────────────────────────────────────────

--[[
	Freezes the camera and the viewmodel for `seconds`. Overlapping calls take
	the longer of the two rather than stacking, so a gib that arrives as both a
	HitConfirmed and a GoreEvent freezes once, for the longer of the two.
]]
function CameraController:hitStop(seconds: number, timeScale: number?)
	if not HITSTOP.Enabled or not seconds or seconds <= 0 then
		return
	end
	-- Where the light of a blow stands in for the rest of it, REDUCE MOTION has no stop either.
	if GoreConfig.staysWhole() and UiMotion.isReduced() then
		return
	end
	local finish = os.clock() + seconds
	if finish > state.hitStopUntil then
		state.hitStopUntil = finish
		state.hitStopScale = math.clamp(timeScale or HITSTOP.TimeScale, 0, 1)
	end
end

--[[ 1 normally, GoreConfig.HitStop.TimeScale during a freeze. ViewmodelController
     multiplies its own delta by this so both stop and start on the same frame. ]]
function CameraController:getTimeScale(): number
	if os.clock() < state.hitStopUntil then
		return state.hitStopScale
	end
	return 1
end

function CameraController:isHitStopped(): boolean
	return os.clock() < state.hitStopUntil
end

--[[
	Holds the view where it is, or lets it go again.

	For the message wheel (UI/CalloutController): while it is open the mouse or
	the right stick is choosing a line, and must not be turning the player round
	as well. Only the turning is held. Walking, the gun's kick and the shake go
	on, because the player is still in the middle of a fight.

	In first person only, which is every living survivor who is not in a turret.
	Anywhere else the camera circles the body, and holding its angle but not its
	place would shake it.
]]
function CameraController:holdLook(on: boolean)
	state.holdingLook = on == true
	state.heldLook = nil
end

-- ── reads ───────────────────────────────────────────────────────────────────

--[[ The look angles BEFORE recoil, shake and impulse. ViewmodelController sways
     off these; swaying off the final camera would make the weapon respond to
     its own kick, which reads as the model coming loose. ]]
function CameraController:getLookAngles(): (number, number)
	return state.lookYaw, state.lookPitch
end

function CameraController:getBaseCFrame(): CFrame
	return state.baseCFrame
end

--[[
	The CFrame a shot is fired along — NOT the camera's.

	It carries GameConfig.Recoil.AimFollow of the recoil and none of the shake or
	explosion impulse, so the view can kick harder than the aim moves and being
	hit cannot steer your bullets.

	Anything that fires, traces or draws a reticle must use this. Reading
	camera.CFrame instead is the bug this exists to fix, and it is invisible in
	testing because at close range the two agree to within a few pixels.
]]
function CameraController:getAimCFrame(): CFrame
	return state.aimCFrame
end

--[[ 0 at the hip, 1 fully down the sights, smoothstepped. The viewmodel reads
     this so the pose and the FOV pull arrive together. ]]
function CameraController:getAimAlpha(): number
	return state.aimEased
end

function CameraController:getTrauma(): number
	return state.trauma
end

--[[ 0 on their feet, 1 in a slide. The viewmodel reads this, so that the gun goes over
     as the view goes down. ]]
function CameraController:getSlideAlpha(): number
	return state.slideAlpha
end

-- ── the frame ───────────────────────────────────────────────────────────────

local function stepAim(dt: number)
	local definition = state.definition
	local aimTime = math.max(if definition then definition.aimTime else 0.2, 1e-3)
	local target = if state.aiming then 1 else 0
	local step = dt / aimTime

	if state.aimAlpha < target then
		state.aimAlpha = math.min(state.aimAlpha + step, target)
	elseif state.aimAlpha > target then
		state.aimAlpha = math.max(state.aimAlpha - step, target)
	end

	local alpha = state.aimAlpha
	-- Smoothstep. A linear FOV ramp is legible as a ramp; this one is legible
	-- as the weapon coming up.
	state.aimEased = alpha * alpha * (3 - 2 * alpha)
end

local function isSliding(): boolean
	if not slideController then
		slideController = Registry.find("SlideController")
	end
	return slideController ~= nil and slideController:isSliding()
end

--[[
	Drops the view to where a crouched head would be, or a sliding one.

	Eased rather than snapped, and driven off the SERVER's attribute rather than
	off the key — the server decides whether a crouch was granted (it refuses one
	from a survivor who is down), and a camera that ducked on a refused request
	would be the view disagreeing with the body. A slide is the player's own game's:
	it has the body on the way before the server has heard.

	One height for both, so that a slide ending in a crouch comes up to it, and does
	not go by way of standing.

	CameraOffset rather than moving the camera CFrame: the offset is applied by
	the humanoid, so it follows the character through everything else this
	controller does to the frame.
]]
local function stepCrouch(dt: number)
	local sliding = isSliding()
	local wanted = if sliding
		then SLIDE.CameraDrop
		elseif Attributes.get(player, Attributes.Player.IsCrouching, false) then CROUCH_DROP
		else 0
	if math.abs(state.low - wanted) < 0.001 then
		state.low = wanted
	else
		state.low += (wanted - state.low) * math.min(dt * (if sliding then SLIDE_SPEED else CROUCH_SPEED), 1)
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = Vector3.new(0, -state.low, 0)
	end
end

--[[ The rest of a slide: over on one side, and wider for as long as the burst lasts. ]]
local function stepSlide(dt: number)
	local sliding = isSliding()
	local step = math.min(dt * SLIDE_SPEED, 1)
	state.slideAlpha += ((if sliding then 1 else 0) - state.slideAlpha) * step

	local lean, widen = 0, 0
	if sliding and not UiMotion.isReduced() then
		widen, lean = slideController:getRush()
	end
	state.slideLean += (lean - state.slideLean) * step
	state.slideWiden += (widen - state.slideWiden) * step
end

-- Whether the player is on a touch screen right now.
local function onTouch(): boolean
	if not inputController then
		inputController = Registry.find("InputController")
	end
	return inputController ~= nil and inputController:isTouchScheme()
end

--[[
	Whether this player is running, for the widening of the view.

	Not whether the key is down. The key is down while they stand still, while they
	are out of breath and while they are too hurt to run, and with TOGGLE SPRINT on
	it is up for the whole of a run. The server says whether they were granted one
	(FL_IsSprinting knows about all of that, and about crouching), and the body
	says whether it is going anywhere.

	Never on touch, where a full push of the stick always runs: a view that is
	always four degrees wider has not got wider. And not under REDUCE MOTION, which
	this is.
]]
local function isRunning(): boolean
	if state.aiming or UiMotion.isReduced() or onTouch() then
		return false
	end
	if Attributes.get(player, PA.IsSprinting, false) ~= true then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local velocity = root.AssemblyLinearVelocity
	return velocity.X * velocity.X + velocity.Z * velocity.Z > SPRINT_MOVING * SPRINT_MOVING
end

local function stepSprint(dt: number)
	local target = if isRunning() then 1 else 0
	state.sprintAlpha += (target - state.sprintAlpha) * math.min(dt * SPRINT_FOV_SPEED, 1)
end

--[[ A weapon's zoom at the player's own field of view. What a zoom does is make
     the middle of the picture a number of times bigger, and that number is the
     ratio of two tangents rather than of two angles: held to, a scope brings the
     same zombie the same distance closer whatever the view from the hip is. At 70
     it is the weapon's own number, untouched. ]]
local function zoomedFov(aimFov: number): number
	if state.fov == HIP_FOV then
		return aimFov
	end
	local half = math.tan(math.rad(state.fov) * 0.5) * math.tan(math.rad(aimFov) * 0.5) / HIP_TAN
	return math.deg(2 * math.atan(half))
end

--[[ Roblox's own speeds for a thumb on the world (its CameraInput): a degree a
     point across, and two thirds of one up and down, which it eases off as the view
     leaves the horizon, to a quarter of it straight up. ]]
local THUMB_ACROSS = math.rad(1)
local THUMB_DOWN = math.rad(0.66)
local THUMB_STEEP = 0.25

--[[
	Whether the view is ours to turn for a thumb that is on a button (turnByThumb).

	Roblox's camera leaves a touch alone that a button has taken, in the scripts we have
	read. Should one of theirs turn for it after all, ours on top would be twice the
	speed. So the first drag only watches: a dozen points of thumb over three frames or
	more, and what Roblox's own camera made of them. Nothing means it is ours, from then on.
]]
local WATCH_POINTS = 12
local WATCH_FRAMES = 3
local WATCH_SHARE = 0.25
local thumb = { ours = false, points = 0, frames = 0, asked = 0, expected = 0, turned = 0 }

local function watchThumb(before: CFrame?, after: CFrame)
	if thumb.asked == 0 then
		return
	end
	if before then
		thumb.expected += thumb.asked
		thumb.turned += before.LookVector:Cross(after.LookVector).Magnitude
	end
	thumb.asked = 0
	thumb.frames += 1
	if thumb.points >= WATCH_POINTS and thumb.frames >= WATCH_FRAMES then
		thumb.ours = thumb.turned < thumb.expected * WATCH_SHARE
		thumb.points, thumb.frames, thumb.expected, thumb.turned = 0, 0, 0, 0
	end
end

--[[
	The turn Roblox has just made, scaled by the player's own sensitivity.

	Roblox's camera reads the hand, turns the camera it finds, and keeps nothing
	from one frame to the next but the camera itself. So the turn is what lies
	between the camera it was handed (beforeLook, taken by the undo step) and the
	one it left, and writing a share of it back to the camera is all there is to
	do: the next frame goes on from there, and nothing drifts.

	Left entirely alone at the default with no zombie in the middle, and wherever nothing is being aimed: a
	teammate being watched, and a screen with buttons on it. A turret is aimed, with
	the same thumb, so it turns at the same speed although its camera hangs back.
]]
local function scaleLook(camera: Camera)
	local after = camera.CFrame
	local before = state.beforeLook
	state.beforeLook = nil
	watchThumb(before, after)
	local newBody = state.newBody
	state.newBody = false
	local share = 1 + (state.aimSensitivity - 1) * state.aimEased
	if state.touchSensitivity ~= 1 and onTouch() then
		share *= state.touchSensitivity
	end
	share *= 1 - (1 - AIM_HELP.Share) * state.slowed
	if share == 1 or not before or newBody then
		return
	end
	local ownEyes = player.CameraMode == Enum.CameraMode.LockFirstPerson
	if not ownEyes and (FreeCursor.isHeld() or Attributes.get(player, PA.ManningTurret, false) ~= true) then
		return
	end

	local was, now = before.LookVector, after.LookVector
	local fromYaw, fromPitch = math.atan2(-was.X, -was.Z), math.asin(math.clamp(was.Y, -1, 1))
	local yaw = wrapAngle(math.atan2(-now.X, -now.Z) - fromYaw)
	local pitch = math.asin(math.clamp(now.Y, -1, 1)) - fromPitch
	if (yaw == 0 and pitch == 0) or math.abs(yaw) > LOOK_JUMP or math.abs(pitch) > LOOK_JUMP then
		return
	end

	local newPitch = math.clamp(fromPitch + pitch * share, -LOOK_PITCH_LIMIT, LOOK_PITCH_LIMIT)
	local turned = CFrame.Angles(0, fromYaw + yaw * share, 0) * CFrame.Angles(newPitch, 0, 0)
	--[[ The camera hangs behind the point it looks at, on the line it looks along, so
	     it swings with the look: half a stud in first person, seven or more on a
	     turret. Pulled in from a wall there, it turns where it stands instead: the
	     place Roblox chose is the only one sure to be clear of that wall, and a swipe
	     would have looked through it. ]]
	local eye = camera.Focus.Position
	local arm = (eye - after.Position).Magnitude
	camera.CFrame = if not ownEyes and arm < TURRET_ZOOM_WALLED
		then CFrame.new(after.Position) * turned
		else CFrame.new(eye) * turned * CFrame.new(0, 0, arm)
end

-- 1, or -1 for a player who has Roblox's camera inverted, which is a thumb's up and down as well.
local function upIsUp(): number
	local ok, way = pcall(function()
		return UserSettings():GetService("UserGameSettings"):GetCameraYInvertValue()
	end)
	return if ok and way == -1 then -1 else 1
end

--[[
	Turns the view by a thumb that is on FIRE, JUMP or CROUCH (TouchController.takeDrag),
	as Roblox turns it for any other.

	Before Roblox's camera, which goes on from wherever it finds the view, and after
	beforeLook is taken, so LOOK SENSITIVITY and AIM SENSITIVITY scale this turn with
	the rest of the frame's (scaleLook).
]]
local function turnByThumb(camera: Camera)
	if not onTouch() then
		return
	end
	local pad = Registry.find("TouchController")
	if not pad or typeof(pad.takeDrag) ~= "function" then
		return
	end
	-- Taken either way, or the view would make up for all of it at once when the hold ends.
	local across, down = pad:takeDrag()
	if (across == 0 and down == 0) or state.holdingLook or FreeCursor.isHeld() then
		return
	end
	if not thumb.ours then
		thumb.points += math.abs(across) + math.abs(down)
		thumb.asked = math.sqrt((across * THUMB_ACROSS) ^ 2 + (down * THUMB_DOWN) ^ 2)
		return
	end
	local look = camera.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z) - across * THUMB_ACROSS
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local ease = 1
	if down * pitch < 0 then
		ease += (THUMB_STEEP - 1) * (2 * math.abs(pitch) / math.pi) ^ 0.75
	end
	pitch -= down * THUMB_DOWN * ease * upIsUp()
	camera.CFrame = CFrame.new(camera.CFrame.Position)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(math.clamp(pitch, -LOOK_PITCH_LIMIT, LOOK_PITCH_LIMIT), 0, 0)
end

--[[ The downed camera. Clamped in the base CFrame rather than as an offset, so
     the restriction is real: the shot direction WeaponController reads is
     clamped too, and a downed survivor genuinely cannot shoot behind themselves. ]]
local function clampDowned(base: CFrame, blend: number): CFrame
	local look = base.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local pitch = math.asin(math.clamp(look.Y, -1, 1))

	--[[ Anchored only while actually down. During the blend back out after a
	     revive this function still runs, and used to take a fresh anchor from
	     wherever the player was looking, which nothing ever cleared: the next
	     time they went down the view was clamped around that stale yaw, up to
	     85 degrees away from whatever knocked them over. ]]
	if not state.anchored and DOWNED_STATES[state.survivorState] then
		state.anchored = true
		state.downedAnchor = yaw
	end

	local clampedYaw = state.downedAnchor
		+ math.clamp(wrapAngle(yaw - state.downedAnchor), -INCAP_YAW_LIMIT, INCAP_YAW_LIMIT)
	local clampedPitch = math.clamp(pitch, INCAP_PITCH_DOWN, INCAP_PITCH_UP)

	local position = base.Position - Vector3.new(0, INCAP_DROP * blend, 0)
	local free = CFrame.new(position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
	local held = CFrame.new(position)
		* CFrame.Angles(0, clampedYaw, 0)
		* CFrame.Angles(clampedPitch, 0, 0)
		* CFrame.Angles(0, 0, INCAP_ROLL)

	return free:Lerp(held, blend)
end

--[[ The view's own eye for walls: past this body and past the horde. See pinViewParams. ]]
local function pastBodies(character: Model?, horde: Instance?): RaycastParams
	if pinViewIgnore[1] ~= character or pinViewIgnore[2] ~= horde then
		pinViewIgnore[1] = character :: any
		pinViewIgnore[2] = horde :: any
		pinViewParams.FilterDescendantsInstances = pinViewIgnore
	end
	return pinViewParams
end

--[[
	Whether a living infected is under the crosshair, or as good as: AIM_HELP says how near,
	and nothing may stand in between.

	The line down the middle of a body is as long as its root part says, so a Tank is
	reached from its knees to its head and a Common from its own. Everything up to the
	question about the wall is sums on one position each, with nothing made and nothing
	asked of the engine but where they are: sixty Commons are under a tenth of a
	millisecond, ten times a second.
]]
local function seesZombie(): boolean
	local horde = Workspace:FindFirstChild("Infected")
	local character = player.Character
	if not horde or not character then
		return false
	end
	local eye, look = state.aimCFrame.Position, state.aimCFrame.LookVector
	local rays = 0
	for _, body in horde:GetChildren() do
		local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			continue
		end
		local at = root.Position
		local along = (at - eye):Dot(look)
		if along <= 1 or along > AIM_HELP.Reach then
			continue
		end
		-- From the middle of the picture, as far off as the body is, to the nearest of its middle line.
		local off = eye + look * along - at
		local tall = root.Size.Y * 1.25
		local up = math.clamp(off.Y, -tall, tall)
		local near = math.max(along * AIM_HELP.Cone, AIM_HELP.Trunk)
		if off.X * off.X + off.Z * off.Z + (off.Y - up) ^ 2 > near * near then
			continue
		end
		local humanoid = body:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end
		rays += 1
		local way = at + Vector3.new(0, up, 0) - eye
		if not Workspace:Raycast(eye, way, pastBodies(character, horde)) then
			return true
		elseif rays >= AIM_HELP.Rays then
			return false
		end
	end
	return false
end

--[[
	AIM HELP, eased toward what the crosshair is over.

	For a thumb and a stick. A mouse stops where the hand does and has no use for it. Not
	in EVERY MAN FOR THEMSELVES, where what is in front of the gun is another player. Not
	with an eye at a scope: a zombie is twice as wide in it, the view would be slow nearly
	all the time, and AIM SENSITIVITY is there for that. And only from the player's own
	eyes, so not in a turret and not while watching a friend.
]]
local function stepAimHelp(dt: number)
	local input = Registry.find("InputController")
	local helps = state.aimHelp
		and input ~= nil
		and input:getScheme() ~= input.Scheme.Desktop
		and player.CameraMode == Enum.CameraMode.LockFirstPerson
		and not NO_CHARACTER_STATES[state.survivorState]
		and not (state.aiming and state.definition and state.definition.scope)
		and not Rivals.isOn()
	if not helps then
		state.overZombie = false
	else
		local now = os.clock()
		if now - state.lookedAt >= AIM_HELP.Every then
			state.lookedAt = now
			state.overZombie = seesZombie()
		end
	end
	local target = if state.overZombie then 1 else 0
	state.slowed += (target - state.slowed) * math.min(dt * AIM_HELP.Ease, 1)
	if target == 0 and state.slowed < 0.01 then
		state.slowed = 0
	end
end

--[[ Whether the floor-pinned view is wanted, and whose it is: pinned by a Hunter,
     with the floor pin on, or on the ground under a Charger's fists. Never while
     the Charger still has them in its arm (the server stands their Humanoid down
     for as long as it carries them), and not in a seat. A turret gunner keeps the turret's view
     (the server gives anybody seated the old ride, not the floor pin), and
     Humanoid.Sit covers any other seat the same way the server's SeatPart
     test does. ]]
local function floorPinned(): string?
	if Attributes.get(player, PA.State, STATE.Spectating) ~= STATE.Pinned then
		return nil
	end
	local kind = Attributes.get(player, PA.PinnedBy, "")
	if kind ~= Enums.Infected.Charger and (kind ~= Enums.Infected.Hunter or not HUNTER_VIEW.FloorPin) then
		return nil
	end
	if Attributes.get(player, PA.ManningTurret, false) == true then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Sit then
		return nil
	end
	return if kind == Enums.Infected.Charger and humanoid.PlatformStand then nil else kind
end

--[[
	The floor-pinned camera, built like the downed one: clamped in the base
	CFrame rather than added as an offset, so the shot direction and the look
	the default camera reads back next frame are clamped too.

	POSITION. Down to the lying head's eye line, HUNTER_VIEW_EYE over the floor
	under the standing body (root minus standing height), and back ViewBack
	(behind the survivor's root, which is where the lying body's head is), both
	scaled by the body's own standing height, so the eye meets the posed head
	on any avatar, and both by the blend, so the move eases in. The safety ray
	runs along the same path first.

	ROTATION. Yaw within ViewYaw of the way the body faces, which is the way
	the Hunter on their chest is, or the Charger over them (its slam lays them
	down facing it): a pinned survivor cannot turn (the server
	turns AutoRotate off for the whole pin), so that facing holds still. Pitch
	from level to ViewPitchMax up: on your back you can look up at the Hunter
	and along your own body, never down through the floor.
]]
local function clampHunterPin(base: CFrame, blend: number): CFrame
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not character or not root then
		return base
	end
	local facing = root.CFrame.LookVector
	local flat = Vector3.new(facing.X, 0, facing.Z)
	if flat.Magnitude < 1e-3 then
		return base
	end
	flat = flat.Unit
	local stand = SurvivorPoseConfig.standHeight(character)
	local scale = stand / 3

	--[[ From the standing eye's height over the floor down to the posed eye's,
	     never up: the whole drop at blend 1, a straight share of it before. ]]
	local eye = base.Position
	local drop = math.max(eye.Y - (root.Position.Y - stand) - HUNTER_VIEW_EYE * scale, 0)
	local offset = Vector3.new(0, -drop * blend, 0) - flat * (HUNTER_VIEW.ViewBack * scale * blend)
	if offset.Magnitude > 1e-3 then
		local hit =
			Workspace:Raycast(eye, offset, pastBodies(character, Workspace:FindFirstChild("Infected")))
		if hit then
			offset = offset.Unit * math.max(hit.Distance - HUNTER_VIEW.ViewClearance, 0)
		end
	end
	local position = eye + offset

	local look = base.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local bodyYaw = math.atan2(-flat.X, -flat.Z)
	local yawLimit = math.rad(HUNTER_VIEW.ViewYaw)
	local clampedYaw = bodyYaw + math.clamp(wrapAngle(yaw - bodyYaw), -yawLimit, yawLimit)
	local clampedPitch =
		math.clamp(pitch, math.rad(HUNTER_VIEW.ViewPitchMin), math.rad(HUNTER_VIEW.ViewPitchMax))

	local free = CFrame.new(position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
	local held = CFrame.new(position) * CFrame.Angles(0, clampedYaw, 0) * CFrame.Angles(clampedPitch, 0, 0)
	return free:Lerp(held, blend)
end

--[[ One Studio line per pin, so a tester can tell "the view did not drop"
     apart from "the client never heard it was a Hunter's floor pin", with the
     numbers the view should reach for this body. `base` is the standing view,
     before either lying view touches it. ]]
local function logHunterView(base: CFrame, kind: string)
	if not (SurvivorPoseConfig.Flags.StudioLog and RunService:IsStudio()) then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not character or not root then
		return
	end
	local stand = SurvivorPoseConfig.standHeight(character)
	local scale = stand / 3
	print(
		string.format(
			"[CameraController] floor-pinned by a %s: the eye goes from %.2f to %.2f above the floor and "
				.. "%.2f back, looking %g to %g degrees up within %g degrees of the body's facing; a wall in the "
				.. "way stops it %g short, measured along its path down",
			kind,
			base.Position.Y - (root.Position.Y - stand),
			HUNTER_VIEW_EYE * scale,
			HUNTER_VIEW.ViewBack * scale,
			HUNTER_VIEW.ViewPitchMin,
			HUNTER_VIEW.ViewPitchMax,
			HUNTER_VIEW.ViewYaw,
			HUNTER_VIEW.ViewClearance
		)
	)
end

--[[
	The two lying views, each eased in and out at INCAP_BLEND_SPEED: the
	floor-pinned one (a Hunter's, or a Charger's fists), then the downed one.

	IN THAT ORDER. The Hunter's view builds its rotation from yaw and pitch
	alone, so applied after the downed view it threw the downed roll away:
	a survivor the Hunter downed lay with a level view until the Hunter's
	blend ran out, about 1.7 s later, and then got the whole 14 degree roll
	in one frame (13.1 degrees, as the review measured it). Applied first,
	it hands the downed view a level base and the roll comes in at the
	downed blend's own pace instead, its first frame the largest step (0.9
	degrees at 60 fps). Its safety ray then starts from the standing eye, as
	it should, not from an eye the downed view has already dropped. The
	positions simply add, so the eye slides from one low eye line to the
	other as one blend falls and the other rises.
]]
local function clampLying(base: CFrame, deltaTime: number): CFrame
	local step = math.min(deltaTime * INCAP_BLEND_SPEED, 1)

	local pinnedBy = floorPinned()
	local hunterTarget = if pinnedBy then 1 else 0
	if pinnedBy and not state.hunterLogged then
		state.hunterLogged = true
		logHunterView(base, pinnedBy)
	elseif hunterTarget == 0 then
		state.hunterLogged = false
	end
	state.hunterView += (hunterTarget - state.hunterView) * step
	if state.hunterView > 0.001 then
		base = clampHunterPin(base, state.hunterView)
	end

	local downedTarget = if DOWNED_STATES[state.survivorState] then 1 else 0
	state.downed += (downedTarget - state.downed) * step
	if state.downed > 0.001 then
		base = clampDowned(base, state.downed)
	elseif downedTarget == 0 then
		state.anchored = false
	end
	return base
end

local function update(deltaTime: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	--[[ A cutscene owns the camera outright: no recoil, shake or aim on top of
	     a scripted shot, and nothing written for the undo step to take back
	     once it lets go. The next frame after it ends starts clean. ]]
	local cutscene = Registry.find("CutsceneController")
	if cutscene and typeof(cutscene.isRunning) == "function" and cutscene:isRunning() then
		state.written = nil
		state.applied = CFrame.identity
		return
	end

	-- Everything on this controller's clock, which hit-stop scales.
	local scale = CameraController:getTimeScale()
	local dt = deltaTime * scale
	stepAimHelp(deltaTime)
	scaleLook(camera)

	--[[ Roblox's camera has already turned by this frame's look input. Its place
	     is kept and its angle put back to the one the hold began at. It turns
	     next frame from whatever is written here, so nothing the mouse did
	     meanwhile is saved up to come out when the hold ends. ]]
	local base = camera.CFrame
	if state.holdingLook and player.CameraMode == Enum.CameraMode.LockFirstPerson then
		local held = state.heldLook or base.Rotation
		state.heldLook = held
		base = CFrame.new(base.Position) * held
	end
	base = clampLying(base, deltaTime)

	-- Recorded before the offsets: this is what the viewmodel sways against.
	local look = base.LookVector
	state.lookYaw = math.atan2(-look.X, -look.Z)
	state.lookPitch = math.asin(math.clamp(look.Y, -1, 1))
	state.baseCFrame = base

	stepAim(dt)
	stepSprint(dt)
	stepCrouch(dt)
	stepSlide(dt)

	local kick = recoil:update(dt)
	local impulseOffset = impulsePosition:update(dt)
	local impulseAngles = impulseRotation:update(dt)

	state.trauma = math.max(state.trauma - TRAUMA_DECAY * dt, 0)

	local lean = SLIDE.CameraRoll * state.slideLean * (1 - state.aimEased * (1 - SLIDE_AIM_LEAN))
	local target = base * CFrame.Angles(math.rad(kick.X), math.rad(kick.Y), math.rad(lean))

	--[[
		Where the shot actually goes, recorded before the shake and the impulse
		are layered on.

		Only AimFollow of the kick, so the camera can punch harder than the aim
		moves — and none of the shake or the explosion impulse, because being hit
		should rattle the frame without steering your bullets. It silently did:
		WeaponController read the finished camera CFrame, so a Tank landing next
		to you threw every round in the magazine and nothing said so.
	]]
	state.aimCFrame = base
		* CFrame.Angles(math.rad(kick.X * RECOIL_AIM_FOLLOW), math.rad(kick.Y * RECOIL_AIM_FOLLOW), 0)

	if state.trauma > 0.001 then
		--[[ Perlin noise rather than random(): consecutive frames have to be
		     related or the result is static, not a shake. Sampling three
		     separate lanes of the same field keeps the axes independent. ]]
		local shake = state.trauma * state.trauma
		local t = os.clock() * state.roughness
		local nx = math.noise(t, 0, 0) * 2
		local ny = math.noise(0, t, 0) * 2
		local nz = math.noise(0, 0, t) * 2
		target = target
			* CFrame.Angles(
				math.rad(MAX_SHAKE_DEGREES * shake * nx),
				math.rad(MAX_SHAKE_DEGREES * shake * ny),
				math.rad(MAX_SHAKE_ROLL_DEGREES * shake * nz)
			)
			* CFrame.new(MAX_SHAKE_STUDS * shake * ny, MAX_SHAKE_STUDS * shake * nx, 0)
	end

	target = target
		* CFrame.new(impulseOffset)
		* CFrame.Angles(math.rad(impulseAngles.X), math.rad(impulseAngles.Y), math.rad(impulseAngles.Z))

	--[[ The freeze itself. Blending toward the previous frame's CFrame by the
	     same factor everything else is stepping at means the camera does not
	     lock solid — it crawls, which is what sells a hit instead of reading as
	     a hitch. At TimeScale 1 this is an exact assignment and costs nothing. ]]
	--[[ Rotation only, and at a rate that does not depend on the frame rate.
	     Blending the whole CFrame pulled the camera's POSITION back too, so a
	     sprinting player's view lagged behind their head through the freeze
	     and snapped forward when it ended, and a fixed per-frame factor froze
	     four times harder at 240 fps than at 60. ]]
	if scale < 1 then
		local alpha = 1 - (1 - scale) ^ math.max(deltaTime * 60, 0)
		local rotation = state.lastCFrame.Rotation:Lerp(target.Rotation, alpha)
		camera.CFrame = CFrame.new(target.Position) * rotation
	else
		camera.CFrame = target
	end
	state.lastCFrame = camera.CFrame
	--[[ What was added on top of the base this frame, for the undo step: the
	     OFFSETS only, measured against the target rather than the written
	     frame, so the hit-stop's freeze is not undone with them. Undoing the
	     freeze too let look input run at full speed under it and land as a
	     jump the frame it ended. ]]
	state.applied = base:ToObjectSpace(target)
	state.written = camera.CFrame

	local definition = state.definition
	local aimFov = zoomedFov(if definition then definition.aimFov else HIP_FOV)
	-- The wider of the two, not both: they go into a slide at a run.
	local hipFov = state.fov
		+ math.max(SPRINT_FOV_BONUS * state.sprintAlpha, SLIDE.CameraWiden * state.slideWiden)
	camera.FieldOfView = hipFov + (aimFov - hipFov) * state.aimEased
end

-- ── state ───────────────────────────────────────────────────────────────────

local function applyCameraMode()
	--[[
		STAND DOWN while a screen owns the mouse.

		This runs on every change of the player's state attribute, and it used to
		run unconditionally — so anything that changed state while a screen was
		open took the cursor back out from under it. A team wipe leaves everyone
		Incapacitated, the results screen opens over that, and the round then
		resets the state: LockFirstPerson, a 0.5 zoom, and a desktop player
		staring at a scoreboard they cannot click. Being downed or revived under
		the pause menu did the same thing to Resume.

		Nothing is lost by skipping it. `state.survivorState` is already up to
		date, so the moment the last screen gives the cursor back FreeCursor asks
		here again and this applies whatever is true THEN — which is the whole
		reason giveBack asks rather than replaying its snapshot.
	]]
	if FreeCursor.isHeld() then
		return
	end

	local survivor = state.survivorState
	if NO_CHARACTER_STATES[survivor] then
		-- Dead or spectating: let the player pull back and watch the team, which
		-- is the only thing left to do and is most of what makes death bearable.
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 128
	elseif Attributes.get(player, PA.ManningTurret, false) == true then
		--[[
			BEHIND THE GUN, NOT INSIDE THE GUNNER.

			The turret's seat is a couple of studs behind the barrel, so locked
			first person put the camera in the gunner's head — looking at the back
			of the gun, with the viewmodel deliberately hidden and nothing else to
			see. You could not tell where the thing was pointing, which is the one
			job the view has while you are driving it.

			So it pulls out, the way a mounted gun does in every game that has one:
			the turret, the arc it covers and the bodies coming down it are all in
			frame at once. A band rather than a fixed distance because a corridor
			and a car park want different amounts of it, and the player is the only
			one who can tell which they are in.

			The floor is well past first person on purpose. Zooming back into the
			gunner's skull is the state this exists to get out of.
		]]
		player.CameraMode = Enum.CameraMode.Classic
		--[[ The far limit first, as in FreeCursor. Roblox brings a near limit that is
		     over the far one down to it, and on foot the far one is half a stud: the
		     other way round, the view stayed in the gunner's skull. ]]
		player.CameraMaxZoomDistance = TURRET_ZOOM_MAX
		player.CameraMinZoomDistance = TURRET_ZOOM_MIN
	else
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 0.5
	end
end

local function refreshState()
	local survivor = Attributes.get(player, PA.State, STATE.Spectating)
	if survivor == state.survivorState then
		return
	end
	state.survivorState = survivor

	if not DOWNED_STATES[survivor] then
		-- Standing back up re-anchors the look cone on the next down.
		state.anchored = false
	end
	applyCameraMode()
end

--[[
	Re-asserts the camera mode this controller believes in.

	Public because it is not the only thing that writes those three properties:
	FreeCursor pushes the camera out and unpins the zoom so a screen with buttons
	on it can be clicked, and has to give the camera back afterwards. Replaying
	the values it captured is not good enough — they are a snapshot of whatever
	was true when the screen OPENED, and the answer can have changed underneath
	it. The main menu closing at round start is exactly that: it captured the
	lobby's spectator camera, the round then put the player in a body, and
	handing back the snapshot parked a live survivor in third person with a free
	mouse for the whole round.

	So FreeCursor asks instead of replaying, and this stays the one authority.
]]
function CameraController:refreshCameraMode()
	applyCameraMode()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function CameraController:init()
	trove:connect(player:GetAttributeChangedSignal(PA.State), refreshState)
	--[[ Sitting down in a turret and standing back up both change the camera and
	     neither changes the survivor state, so refreshState would never hear
	     about it. applyCameraMode directly: there is no cached state to refresh. ]]
	trove:connect(player:GetAttributeChangedSignal(PA.ManningTurret), applyCameraMode)
	refreshState()
	applyCameraMode()
end

function CameraController:start()
	trove:connect(Remotes.Event.CameraImpulse.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		CameraController:impulse(payload.position, payload.rotation, payload.decay)
		-- Not through impulse, which SCREEN SHAKE turns off: this has a switch of its own.
		if typeof(payload.position) == "Vector3" then
			Rumble.blow(payload.position.Magnitude)
		end
	end)

	--[[
		Two sources of hit-stop, merged by taking the longer.

		HitConfirmed is the reliable one: it is sent to the attacker on every
		kill, unconditionally. GoreEvent is the precise one: it knows whether the
		body came apart, and carries GibSeconds when it did — but it is range
		culled and rate limited, so a kill during a full horde may not produce
		one. Neither alone is enough; together the freeze always lands and is the
		right length whenever the server had the budget to say so.
	]]
	trove:connect(Remotes.Event.HitConfirmed.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or not payload.killed then
			return
		end
		local seconds = if payload.isHeadshot then HITSTOP.HeadshotKillSeconds else HITSTOP.KillSeconds
		CameraController:hitStop(seconds)
		Rumble.kill()
	end)

	trove:connect(Remotes.Event.GoreEvent.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		-- The freeze belongs to whoever earned it. Freezing all four survivors
		-- every time one of them kills a Common would be unreadable.
		if payload.attacker ~= player then
			return
		end
		CameraController:hitStop(payload.hitStop, payload.timeScale)
	end)

	-- The event Roblox's own camera goes by, so both know of it by the same frame. See scaleLook.
	trove:connect(player.CharacterAdded, function()
		state.newBody = true
	end)

	--[[
		TAKE LAST FRAME'S OFFSETS BACK OFF before Roblox's camera reads the CFrame.

		Roblox's camera builds each frame's look direction from the camera's
		CURRENT CFrame, which is whatever this controller wrote last frame. So
		every offset added on top (the recoil spring, the shake, an explosion's
		impulse) was read back as the player's own aim and added again the next
		frame: recoil never gave back and kept climbing (ALPHA_04's "guns never
		stopped climbing"), a shake became a random walk of the view, and a
		Tank's impulse turned the camera for good. Removing exactly what was
		added, just before the camera module runs, makes every offset an offset
		again. The downed clamp is folded into the base, so it stays.

		Only when the camera is still where this controller left it: anything
		else that moved it since (a menu, a spectate cut) owns it this frame.
	]]
	RunService:BindToRenderStep(RENDER_NAME .. "_Undo", UNDO_PRIORITY, function()
		local camera = Workspace.CurrentCamera
		local written = state.written
		state.written = nil
		if camera and written and camera.CFrame == written then
			--[[ Straightened: with no body to look out of, as in the menu, Roblox's camera leaves the CFrame as it
			     finds it. Taking back and putting on again then has three times the rounding of one frame in the
			     next, and half a second later the camera has no place at all, for good. Roblox straightens what a
			     part is given and says nothing of cameras. ]]
			camera.CFrame = (camera.CFrame * state.applied:Inverse()):Orthonormalize()
		end
		state.applied = CFrame.identity
		-- What Roblox is about to turn: see scaleLook.
		state.beforeLook = if camera then camera.CFrame else nil
		if camera then
			turnByThumb(camera)
		end
	end)
	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, update)
	trove:add(function()
		RunService:UnbindFromRenderStep(RENDER_NAME .. "_Undo")
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
end

function CameraController:onInitialState(_payload: any)
	refreshState()
end

function CameraController:destroy()
	trove:destroy()
end

Registry.register("CameraController", CameraController)

return CameraController
