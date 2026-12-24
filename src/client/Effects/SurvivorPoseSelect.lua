--!nonstrict
--[[
	SurvivorPoseSelect — which pose a teammate should be in, and how it moves.

	SurvivorPoseController asks this, every frame, for each body it poses:

	  * observe(): read the body's replicated state (FL_State, FL_PinnedBy, the
	    revive bar, health, reload, the shots it fires, FL_IsSliding) and keep the
	    few running values the poses need: time in state, speed, the partner who
	    pinned it, the teammate reviving it;
	  * key(): the pose for that state (spec A6), with the Smoker's drag/hold
	    hysteresis and the Charger's carry/pummel rule; an upright body has none
	    unless it is sliding;
	  * build(): the pose's angles for this frame, with everything that makes it
	    alive (B3): aim and recoil on the downed pistol, the reload, the sit-up
	    while being revived, weakening as the bleed-out nears, breathing, writhe,
	    flinches on hits, the pummel's slams, the Jockey's stagger.

	Everything is read every frame rather than kept up to date by events, so the
	order attributes arrive in never matters: the server writes State before
	PinnedBy, and a body seen for the first time mid-pin is posed correctly on
	the first frame anyway.

	A Studio mannequin (the Poses lineup) is read the same way from attributes
	on the model itself (Attributes.PoseMannequin), so the lineup exercises this
	exact code.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationConfig = require(Shared.Config.AnimationConfig)
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Spring = require(Shared.Util.Spring)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)
local WeaponConfig = require(Shared.Config.WeaponConfig)
local SurvivorPoseFit = require(script.Parent.SurvivorPoseFit)
local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local PA = Attributes.Player
local LA = Attributes.Loadout
local IA = Attributes.Infected
local PM = Attributes.PoseMannequin
local STATE = Enums.SurvivorState
local FIT = SurvivorPoseConfig.Fit
local LEDGE = SurvivorPoseConfig.Ledge
local DOWNED = SurvivorPoseConfig.Downed
local CHARGER = SurvivorPoseConfig.Charger
local JOCKEY = SurvivorPoseConfig.Jockey
local SLIDE = SurvivorPoseConfig.Slide
local HEAL = SurvivorPoseConfig.Heal
local MOTION = SurvivorPoseConfig.Motion
local JOLT = SurvivorPoseConfig.Jolt
local LINEUP = SurvivorPoseConfig.Lineup
local HANG_TIME = GameConfig.Survivor.LedgeHangTime

local SurvivorPoseSelect = {}

-- What a lineup mannequin is told to show, as the FL_Healing of a real survivor.
local MANNEQUIN_HEAL: { [string]: string } = { Heal = "Self", HealFriend = "Friend" }
local HEAL_KEYS = table.freeze({ HealKneel = true, HealStand = true, HealFriend = true })

--[[ The states a body is "alive" in, for the corpse rule: a body this client
     has seen in one of these and then sees Dead is held where it fell. ]]
local ALIVE = table.freeze({
	[STATE.Healthy] = true,
	[STATE.Hurt] = true,
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
})
local UPRIGHT = table.freeze({
	[STATE.Healthy] = true,
	[STATE.Hurt] = true,
})
-- The slots a gun can be in, and where the id of the one in it is written.
local GUN_ID = table.freeze({
	[Enums.Slot.Primary] = LA.PrimaryId,
	[Enums.Slot.Secondary] = LA.SecondaryId,
})

-- Motion rows that are the ledge's leg kicks: scaled down by the pull-up and the final seconds.
local KICK_FIELDS = table.freeze({ hipR = true, hipL = true, kneeR = true, kneeL = true })
local BEND_FIELDS = table.freeze({ "elbowR", "elbowL", "kneeR", "kneeL" })
--[[ The elbow and knee range every pose stays inside, whatever is added on top
     (a wall fold on a bent knee could otherwise fold the shin through the
     thigh). The same range scripts/pose_previz.py checks. ]]
local BEND_MAX = 150
--[[ Seconds for a teammate's inferred rescuer to fade the head turn in or out,
     and how often the inference is redone. ]]
local RESCUER_FADE_RATE = 4
local RESCUER_INTERVAL = 0.1
-- How fast the aimed pistol follows a new shot's direction (per second).
local AIM_FOLLOW_RATE = 20
--[[ A root that jumps further than this in one frame was teleported (a ledge
     recovery, a Charger's slam landing), not moving: the speed ignores it. ]]
local TELEPORT_STEP = 8
--[[ The fastest the revive sit-up weight and the pull-up progress may move,
     per second, either way (spec delta D8). The server drops a cancelled
     revive or pull-up to 0 in one write, which snapped the elbow 49 degrees
     in a frame; at this rate the body eases back over 0.2 s. A revive bar
     filling normally moves far slower and is followed exactly. ]]
local PROGRESS_RATE = 1 / 0.2

local TWO_PI = 2 * math.pi
--[[ What Reduce Motion leaves of the movement (B3): half the motion, the
     writhe, the slam, the scrabble and the tremble; no jolts and no settle. ]]
local REDUCED_GAIN = 0.5

--[[ Shots fired by each player, from the WeaponFired remote. Kept as a count
     so every body that cares sees each shot exactly once, however many frames
     pass between the event and its next look. ]]
local shots: { [Player]: { count: number, at: number, direction: Vector3? } } = setmetatable(
	{},
	{ __mode = "k" }
)

-- ── small helpers ───────────────────────────────────────────────────────────

local function smoothstep(w: number): number
	w = math.clamp(w, 0, 1)
	return w * w * (3 - 2 * w)
end

local function approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

local function lerpVector(a: Vector3, b: Vector3, t: number): Vector3
	return a + (b - a) * t
end

-- Moves `current` toward `target` by at most `step`.
local function toward(current: number, target: number, step: number): number
	if current < target then
		return math.min(target, current + step)
	end
	return math.max(target, current - step)
end

local function addX(pose, field: string, degrees: number)
	pose[field] += Vector3.new(degrees, 0, 0)
end

local function addAxis(pose, field: string, axis: number, value: number)
	local current = pose[field]
	if typeof(current) == "Vector3" then
		if axis == 1 then
			pose[field] = current + Vector3.new(value, 0, 0)
		elseif axis == 2 then
			pose[field] = current + Vector3.new(0, value, 0)
		else
			pose[field] = current + Vector3.new(0, 0, value)
		end
	elseif typeof(current) == "number" then
		pose[field] = current + value
	end
end

--[[
	The recoil spring is stepped in fixed slices of this many seconds, whatever
	the frame rate. At this stiffness (speed 30) Spring's integrator is coarse
	at a whole frame per step: a kick sized for 60 frames a second peaked at
	0.17 on a 30 fps client and 1.69 at 144 fps. In 1/240 s slices the peak is
	0.99 to 1.00 at every frame rate from 30 to 240 (checked offline).
]]
local RECOIL_STEP = 1 / 240

--[[ The size of one shot's kick on the recoil spring, so the kick peaks at
     about 1 (B3: "sized so the peak r is about 1"). Measured once by running
     the same Spring the poses use, in the same slices. ]]
local function unitPeak(): number
	local spring = Spring.new(0, DOWNED.RecoilSpeed, DOWNED.RecoilDamping)
	spring:impulse(1)
	local peak = 0
	for _ = 1, 240 do
		peak = math.max(peak, spring:update(RECOIL_STEP))
	end
	return peak
end
local RECOIL_KICK = 1 / unitPeak()

-- A smooth 0 → 1 → 0 bump: rising over `rise` seconds, falling over `fall`.
local function envelope(t: number, rise: number, fall: number): number
	if t <= 0 or t >= rise + fall then
		return 0
	end
	if t < rise then
		return smoothstep(t / rise)
	end
	return 1 - smoothstep((t - rise) / fall)
end

-- ── reading a body ──────────────────────────────────────────────────────────

--[[ One value off the subject: a Player attribute for a real survivor, the
     mannequin's own attribute for a lineup stand-in. ]]
local function read(sub, playerKey: string?, mannequinKey: string?, default: any): any
	if sub.mannequin then
		if not mannequinKey then
			return default
		end
		return Attributes.get(sub.model, mannequinKey, default)
	end
	if not playerKey or not sub.player then
		return default
	end
	return Attributes.get(sub.player, playerKey, default)
end

--[[ Whether both hands are on what this body holds. CarryVisualService plays a
     gun class its own two-handed hold (AnimationConfig.Weapon) and gives
     anything else Roblox's one-armed one, which leaves the left arm swinging to
     the run. A lineup mannequin has no slots, only what is in its hands. ]]
local function twoHanded(sub): boolean
	if sub.mannequin then
		return sub.model:FindFirstChild("FL_CarriedHands") ~= nil
	end
	local slot = GUN_ID[read(sub, LA.ActiveSlot, nil, "")]
	local definition = if slot then WeaponConfig.get(read(sub, slot, nil, "")) else nil
	local set = if definition then AnimationConfig.forWeaponClass(definition.class) else nil
	return set ~= nil and set.idle ~= nil
end

--[[ The root of whichever model an ObjectValue, a beam or a search turned up,
     or nil. ]]
local function rootOf(model: Instance?): BasePart?
	if model and model:IsA("Model") then
		return RigUtil.getRoot(model)
	end
	return nil
end

--[[
	Who pinned this body (A6 "Partner lookup"):
	  * any subject, a lineup mannequin or a real character, that carries the
	    lineup's FL_PosePartner ObjectValue is paired with what it points at,
	    before any search: the Studio pin switches (Poses:pin:Tongue and the
	    rest) put their stand-ins in the lineup's Partners folder, never in
	    Workspace.Infected, and link the pinned player's character to them;
	  * a Smoker is the Tongue whose beam ends on this body's FL_TongueTo
	    (Tongue.lua drawLine), else the nearest Tongue within SmokerRange;
	  * a Charger is the nearest live Charger within ChargerRange.
	Hunters and Jockeys need no partner.
]]
local function findPartner(sub, root: BasePart): BasePart?
	local link = sub.model:FindFirstChild(LINEUP.PartnerLink)
	if link and link:IsA("ObjectValue") then
		local linked = rootOf(link.Value)
		if linked or sub.mannequin then
			return linked
		end
	end
	if sub.mannequin then
		return nil
	end
	local kind = sub.pinnedBy
	if kind ~= Enums.Infected.Tongue and kind ~= Enums.Infected.Charger then
		return nil
	end
	local infected = Workspace:FindFirstChild("Infected")
	if not infected then
		return nil
	end
	local tongueEnd = if kind == Enums.Infected.Tongue then root:FindFirstChild("FL_TongueTo") else nil
	local range = if kind == Enums.Infected.Tongue then FIT.SmokerRange else FIT.ChargerRange
	local best, bestDistance = nil, range
	for _, model in infected:GetChildren() do
		if model:GetAttribute(IA.Kind) ~= kind or model:GetAttribute(IA.IsDead) == true then
			continue
		end
		local other = rootOf(model)
		if not other then
			continue
		end
		if tongueEnd then
			local from = other:FindFirstChild("FL_TongueFrom")
			local beam = from and from:FindFirstChild("FL_Tongue")
			if beam and beam:IsA("Beam") and beam.Attachment1 == tongueEnd then
				return other
			end
		end
		local distance = (other.Position - root.Position).Magnitude
		if distance <= bestDistance then
			best, bestDistance = other, distance
		end
	end
	return best
end

--[[ The teammate reviving this body, inferred (A6): the nearest upright
     survivor whose revive bar matches this body's, close enough to be the
     one holding the button. The server shows the same progress on both. ]]
local function findRescuer(sub, root: BasePart): BasePart?
	local progress = sub.progress
	local best, bestDistance = nil, FIT.RescuerRange
	for _, other in Players:GetPlayers() do
		if other == sub.player or not UPRIGHT[Attributes.get(other, PA.State, "")] then
			continue
		end
		local theirs = Attributes.get(other, PA.ReviveProgress, 0)
		if math.abs(theirs - progress) > FIT.RescuerMatch then
			continue
		end
		local character = other.Character
		local otherRoot = character and RigUtil.getRoot(character)
		if otherRoot then
			local distance = (otherRoot.Position - root.Position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = otherRoot, distance
			end
		end
	end
	return best
end

-- ── public: state ───────────────────────────────────────────────────────────

--[[ A fresh record for one body. `seed` makes its writhe timing its own. ]]
function SurvivorPoseSelect.newSubject(model: Model, player: Player?, mannequin: boolean, seed: number)
	return {
		model = model,
		player = player,
		mannequin = mannequin,
		state = "",
		stateSince = os.clock(),
		clock = 0,
		pinnedBy = "",
		progress = 0,
		reviveWeight = 0,
		pull = 0,
		health = nil,
		hitAt = -math.huge,
		reloading = false,
		sliding = false,
		healing = "",
		healSince = 0,
		healSeconds = 0,
		stillSince = nil,
		blackAndWhite = false,
		velocity = Vector3.zero,
		lastPosition = nil,
		speed = 0,
		partner = nil,
		partnerAt = -math.huge,
		partnerPin = "",
		rescuer = nil,
		rescuerAt = -math.huge,
		rescuerFade = 0,
		shotsSeen = nil,
		shotAt = -math.huge,
		shotDirection = nil,
		shotPitch = 0,
		aim = 0,
		aimPitch = 0,
		aimYaw = 0,
		recoil = Spring.new(0, DOWNED.RecoilSpeed, DOWNED.RecoilDamping),
		recoilClock = 0,
		reload = 0,
		rng = Random.new(seed),
		writheNext = math.huge,
		writheStart = -math.huge,
		unknownSince = nil,
	}
end

--[[ Seconds since FL_State last changed, as this client saw it, plus the
     mannequin's own head start. A body first seen mid-state counts from then. ]]
function SurvivorPoseSelect.timeInState(sub, now: number): number
	return now - sub.stateSince + sub.clock
end

--[[ Whether this subject is in a state that counts as alive (the corpse rule). ]]
function SurvivorPoseSelect.isAlive(sub): boolean
	return ALIVE[sub.state] == true
end

--[[
	Reads everything the poses need for one body this frame: state and its age,
	pin kind, progress, hits (Health plus TempHealth dropping by HitDrop between
	two looks), reload, black and white, speed (root position deltas smoothed
	over SpeedTau, which also works for anchored and CFramed roots), new shots,
	and, a few times a second, the partner and the rescuer.
]]
function SurvivorPoseSelect.observe(sub, rig, now: number, dt: number)
	local root = rig.root
	local state = read(sub, PA.State, PM.State, "")
	if state ~= sub.state then
		sub.state = state
		sub.stateSince = now
		sub.reviveWeight = 0
		sub.pull = 0
		if state == STATE.Incapacitated then
			sub.writheNext = now + sub.rng:NextNumber(DOWNED.WritheMin, DOWNED.WritheMax)
		end
	end
	sub.clock = if sub.mannequin then read(sub, nil, PM.Clock, 0) else 0
	sub.pinnedBy = read(sub, PA.PinnedBy, PM.PinnedBy, "")
	sub.progress = read(sub, PA.ReviveProgress, PM.Progress, 0)
	--[[ What the pose shows of the revive and the pull-up: the bar's own value
	     eased at PROGRESS_RATE, so a cancelled one settles back instead of
	     snapping. The raw bar still decides the key and finds the rescuer. ]]
	local stepLimit = dt * PROGRESS_RATE
	local reviveTarget = if state == STATE.Incapacitated
		then smoothstep(sub.progress / DOWNED.ReviveFull)
		else 0
	sub.reviveWeight = toward(sub.reviveWeight, reviveTarget, stepLimit)
	local pullTarget = if state == STATE.LedgeHanging then math.clamp(sub.progress, 0, 1) else 0
	sub.pull = toward(sub.pull, pullTarget, stepLimit)
	sub.blackAndWhite = read(sub, PA.IsBlackAndWhite, nil, false) == true
	sub.reloading = read(sub, LA.IsReloading, PM.Reloading, false) == true
	sub.sliding = if sub.mannequin
		then read(sub, nil, PM.Variant, "") == "Slide"
		else read(sub, PA.IsSliding, nil, false) == true

	local healing = if sub.mannequin
		then MANNEQUIN_HEAL[read(sub, nil, PM.Variant, "")] or ""
		else read(sub, PA.Healing, nil, "")
	if healing ~= sub.healing then
		sub.healing, sub.healSince = healing, now
	end
	sub.healSeconds = read(sub, PA.HealSeconds, nil, if sub.mannequin then 5 else 0)

	local health = if sub.mannequin
		then read(sub, nil, PM.Health, 100)
		else read(sub, PA.Health, nil, 0) + read(sub, PA.TempHealth, nil, 0)
	if sub.health and sub.health - health >= FIT.HitDrop then
		sub.hitAt = now
	end
	sub.health = health

	-- Speed: smoothed position deltas, ignoring teleports.
	local position = root.Position
	local last = sub.lastPosition
	sub.lastPosition = position
	if last and dt > 0 then
		local step = position - last
		if step.Magnitude <= TELEPORT_STEP then
			local alpha = 1 - math.exp(-dt / FIT.SpeedTau)
			sub.velocity += (step / dt - sub.velocity) * alpha
		end
	end
	local v = sub.velocity
	sub.speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if sub.speed > HEAL.KneelFrom then
		sub.stillSince = nil
	elseif not sub.stillSince then
		sub.stillSince = now
	end

	-- Shots: a player's from the remote, a mannequin's from its Shot counter.
	local count, direction = nil, nil
	if sub.mannequin then
		count = read(sub, nil, PM.Shot, 0)
		sub.shotPitch = read(sub, nil, PM.ShotPitch, 0)
	elseif sub.player then
		-- No record yet is zero shots, so the very first one counts as new.
		local record = shots[sub.player]
		count = if record then record.count else 0
		direction = if record then record.direction else nil
	end
	if count ~= nil then
		if sub.shotsSeen ~= nil and count ~= sub.shotsSeen then
			local fresh = math.clamp(if typeof(count) == "number" then count - sub.shotsSeen else 1, 1, 3)
			sub.shotAt = now
			sub.shotDirection = direction
			sub.recoil:impulse(RECOIL_KICK * fresh)
		end
		sub.shotsSeen = count
	end
	if now - sub.shotAt < DOWNED.AimHold then
		sub.aim = math.min(1, sub.aim + dt / DOWNED.AimIn)
	else
		sub.aim = math.max(0, sub.aim - dt / DOWNED.AimOut)
	end
	if sub.reloading then
		sub.reload = math.min(1, sub.reload + dt / DOWNED.ReloadBlend)
	else
		sub.reload = math.max(0, sub.reload - dt / DOWNED.ReloadBlend)
	end
	sub.recoilClock += dt
	while sub.recoilClock >= RECOIL_STEP do
		sub.recoilClock -= RECOIL_STEP
		sub.recoil:update(RECOIL_STEP)
	end

	--[[ The partner, every PartnerRefresh, and at once when the pin changes:
	     a pose that faces its partner starts out facing it (A5). ]]
	local pin = state .. "/" .. sub.pinnedBy
	if now - sub.partnerAt >= FIT.PartnerRefresh or pin ~= sub.partnerPin then
		sub.partnerAt = now
		sub.partnerPin = pin
		sub.partner = if state == STATE.Pinned or sub.mannequin then findPartner(sub, root) else nil
	end
	if state == STATE.Incapacitated and sub.progress > 0 and not sub.mannequin then
		if now - sub.rescuerAt >= RESCUER_INTERVAL then
			sub.rescuerAt = now
			sub.rescuer = findRescuer(sub, root)
		end
	else
		sub.rescuer = nil
	end
	sub.rescuerFade = approach(sub.rescuerFade, if sub.rescuer then 1 else 0, RESCUER_FADE_RATE, dt)
end

--[[
	The pose for this body's state (A6), or nil for none. `current` is the key
	it is in now, for the hysteresis and the unknown-pin wait. The corpse is
	the controller's: it follows rules no single frame's state can decide.
]]
function SurvivorPoseSelect.key(sub, current: string?, humanoid: Humanoid, now: number): string?
	local state = sub.state
	if state ~= STATE.Pinned then
		sub.unknownSince = nil
	end
	if state == STATE.Incapacitated then
		return "Downed"
	elseif state == STATE.LedgeHanging then
		local late = SurvivorPoseSelect.timeInState(sub, now) >= HANG_TIME - LEDGE.LateBefore
		return if late and sub.progress <= 0 then "LedgeLate" else "Ledge"
	elseif state ~= STATE.Pinned then
		if sub.sliding and UPRIGHT[state] then
			return if twoHanded(sub) then "Slide" else "SlideOneHand"
		end
		if sub.healing ~= "" and UPRIGHT[state] then
			-- A medkit. On a friend it is both hands out to them, wherever its owner stands.
			if sub.healing == "Friend" then
				return "HealFriend"
			end
			-- Down on a knee where it stands, and only up out of it for a real step.
			local kneels = if current == "HealKneel"
				then sub.speed < HEAL.KneelTo
				else sub.stillSince ~= nil and now - sub.stillSince >= HEAL.KneelAfter
			return if kneels then "HealKneel" else "HealStand"
		end
		return nil
	end

	local kind = sub.pinnedBy
	if kind == Enums.Infected.Hunter then
		sub.unknownSince = nil
		local fend = sub.mannequin and read(sub, nil, PM.Variant, "") == "Fend"
		return if SurvivorPoseConfig.Hunter.FloorPin and not fend then "HunterPin" else "HunterFend"
	elseif kind == Enums.Infected.Tongue then
		sub.unknownSince = nil
		local root = sub.lastPosition
		local partner = sub.partner
		local distance = math.huge
		if partner and root then
			distance = Vector3.new(partner.Position.X - root.X, 0, partner.Position.Z - root.Z).Magnitude
		end
		if current == "SmokerHold" then
			local drag = distance > FIT.SmokerDragFar or sub.speed > FIT.SmokerDragSpeed
			return if drag then "SmokerDrag" else "SmokerHold"
		elseif current == "SmokerDrag" then
			local hold = distance <= FIT.SmokerHoldNear and sub.speed < FIT.SmokerHoldSpeed
			return if hold then "SmokerHold" else "SmokerDrag"
		end
		local drag = distance > FIT.SmokerHoldNear or sub.speed > FIT.SmokerHoldSpeed
		return if drag then "SmokerDrag" else "SmokerHold"
	elseif kind == Enums.Infected.Charger then
		sub.unknownSince = nil
		local partner = sub.partner
		local near = partner ~= nil
			and sub.lastPosition ~= nil
			and (partner.Position - sub.lastPosition).Magnitude <= FIT.CarryNear
		if humanoid.PlatformStand or (sub.speed > FIT.CarrySpeed and near) then
			return "ChargerCarry"
		end
		return "ChargerPummel"
	elseif kind == Enums.Infected.Jockey then
		sub.unknownSince = nil
		return "JockeyRide"
	end
	-- Pinned with no kind yet (or one with no pose): hold on, then struggle.
	sub.unknownSince = sub.unknownSince or now
	if now - sub.unknownSince >= FIT.UnknownPinWait then
		return "Struggle"
	end
	return current
end

--[[ Which way a sliding body is going, for the way its legs point. A lineup
     mannequin stands still, so its way is made up, as the Jockey's steering is:
     forward, swinging as far as the legs turn to one side and then the other. ]]
function SurvivorPoseSelect.travel(sub, rootCFrame: CFrame, t: number): Vector3
	if not sub.mannequin then
		return sub.velocity
	end
	local swing = math.rad(SLIDE.TravelYaw) * math.sin(TWO_PI * t / SLIDE.ShowTurn)
	return (rootCFrame * CFrame.Angles(0, swing, 0)).LookVector * JOCKEY.ShowSpeed
end

--[[ Whether a ledge hang has reached its final seconds (A5 step 13): weaker
     kicks and a trembling grip from LedgeHangTime - FinalBefore on. ]]
function SurvivorPoseSelect.finalSeconds(sub, now: number): boolean
	return SurvivorPoseSelect.timeInState(sub, now) >= HANG_TIME - LEDGE.FinalBefore
end

-- ── public: building the pose ───────────────────────────────────────────────

local function applyMotion(out, rows, t: number, gain: number, kickGain: number, breath)
	for _, row in rows do
		local field = row[1]
		local amp, hz, phase = row[3], row[4], row[5]
		if breath and field == "trunk" and row[2] == 1 then
			amp, hz, phase = breath[1], breath[2], breath[3]
		end
		local wave = math.sin(TWO_PI * hz * t + phase)
		if row[6] == 1 then
			wave = math.max(0, wave)
		elseif row[6] == 2 then
			wave = 0.5 + 0.5 * wave
		end
		local scale = if KICK_FIELDS[field] then gain * kickGain else gain
		addAxis(out, field, row[2], amp * wave * scale)
	end
end

--[[ The downed sub-states (B3): the revive sit-up, aim, recoil, reload,
     weakening, the head turned toward a rescuer, and the writhe. ]]
local function buildDowned(sub, ctx, out)
	local now = ctx.now
	-- Revive: blend toward DownedRevive by the revive bar (eased, see observe).
	local revive = ctx.revive
	local weight = sub.reviveWeight
	if revive and weight > 0 then
		for field, value in out do
			local other = revive[field]
			if typeof(value) == "Vector3" and typeof(other) == "Vector3" then
				out[field] = lerpVector(value, other, weight)
			elseif typeof(value) == "number" and typeof(other) == "number" then
				out[field] = value + (other - value) * weight
			end
		end
	end

	-- Aim: the shot's pitch and yaw in the pose frame.
	local pitch, yaw = 0, 0
	if sub.mannequin then
		pitch = sub.shotPitch
	elseif sub.shotDirection and sub.shotDirection.Magnitude > 0 then
		local d = ctx.frame:VectorToObjectSpace(sub.shotDirection.Unit)
		pitch = math.deg(math.asin(math.clamp(d.Y, -1, 1)))
		yaw = math.deg(math.atan2(-d.X, -d.Z))
	end
	sub.aimPitch = approach(
		sub.aimPitch,
		math.clamp(pitch, DOWNED.AimPitchMin, DOWNED.AimPitchMax),
		AIM_FOLLOW_RATE,
		ctx.dt
	)
	sub.aimYaw = approach(sub.aimYaw, math.clamp(yaw, -DOWNED.AimYaw, DOWNED.AimYaw), AIM_FOLLOW_RATE, ctx.dt)
	--[[ Pitch raises the arm at the shoulder. Yaw (spec delta D6) is not added
	     to shoulderR.y, which only rolled the arm about its own length and
	     moved the forearm 3 to 4 of 25 degrees: it goes in `aimYaw`, which
	     PoseRig turns the whole arm by about the pose frame's vertical. ]]
	if sub.aim > 0 then
		out.shoulderR += Vector3.new(sub.aim * sub.aimPitch, 0, 0)
		out.aimYaw = sub.aim * sub.aimYaw
	end

	-- Reload: blend to the reload hold, which overrides the aim.
	if sub.reload > 0 then
		local w = smoothstep(sub.reload)
		local shoulder =
			Vector3.new(DOWNED.ReloadShoulder[1], DOWNED.ReloadShoulder[2], DOWNED.ReloadShoulder[3])
		local wrist = Vector3.new(DOWNED.ReloadWrist[1], DOWNED.ReloadWrist[2], DOWNED.ReloadWrist[3])
		out.shoulderR = lerpVector(out.shoulderR, shoulder, w)
		out.elbowR += (DOWNED.ReloadElbow - out.elbowR) * w
		out.wristR = lerpVector(out.wristR, wrist, w)
		if out.aimYaw then
			out.aimYaw *= 1 - w
		end
	end

	-- Recoil, on top of whatever the arm is doing.
	local r = sub.recoil.position
	if r ~= 0 then
		addX(out, "shoulderR", DOWNED.RecoilShoulder * r)
		out.elbowR += DOWNED.RecoilElbow * r
		addX(out, "neck", DOWNED.RecoilNeck * r)
	end

	-- Weakening: the arm sags and the head drops as the bleed-out nears.
	local weak = math.clamp(
		(SurvivorPoseSelect.timeInState(sub, now) - DOWNED.WeakFrom) / (DOWNED.WeakTo - DOWNED.WeakFrom),
		0,
		1
	)
	if weak > 0 then
		addX(out, "shoulderR", DOWNED.WeakAim * weak)
		addX(out, "trunk", DOWNED.WeakTrunk * weak)
		addX(out, "neck", DOWNED.WeakNeck * weak)
	end

	-- The head turns toward whoever is reviving.
	if sub.rescuerFade > 0.001 and sub.rescuer then
		local bearing = SurvivorPoseFit.bearing(ctx.rootPosition, sub.rescuer.Position)
		if bearing then
			local facing = SurvivorPoseFit.yawOf(ctx.frame)
			local relative = math.deg((bearing - facing + math.pi) % TWO_PI - math.pi)
			local turn = math.clamp(relative, -DOWNED.RescuerYaw, DOWNED.RescuerYaw)
			out.neck += Vector3.new(0, turn * sub.rescuerFade, 0)
		end
	end

	-- Writhe: every few seconds the right leg draws up and settles.
	if now >= sub.writheNext then
		sub.writheStart = now
		sub.writheNext = now + sub.rng:NextNumber(DOWNED.WritheMin, DOWNED.WritheMax)
	end
	local writhe = envelope(now - sub.writheStart, DOWNED.WritheRise, DOWNED.WritheFall) * ctx.gain
	if writhe > 0 then
		addX(out, "hipR", DOWNED.WritheHip * writhe)
		out.kneeR += DOWNED.WritheKnee * writhe
	end
end

--[[ The pummel's slam cycle (B3), phased so the slam lands on the hit:
     c = time since the last hit (or the pose start) + SlamImpactAt, wrapped by
     SlamPeriod. Lift eases out to the top, falls in by SlamImpactAt, then a
     small bounce. With no hits seen (God mode) it simply keeps cycling from
     the last one, which is the FreeRunAfter behaviour. ]]
local function buildPummel(sub, ctx, out)
	local reference = if sub.hitAt >= ctx.keyStart then sub.hitAt else ctx.keyStart
	local c = ((ctx.now - reference) + CHARGER.SlamImpactAt) % CHARGER.SlamPeriod
	local lift, bounce, flop = 0, 0, 0
	if c < CHARGER.SlamLiftEnd then
		local u = c / CHARGER.SlamLiftEnd
		lift = 1 - (1 - u) * (1 - u)
	elseif c < CHARGER.SlamImpactAt then
		local u = (c - CHARGER.SlamLiftEnd) / (CHARGER.SlamImpactAt - CHARGER.SlamLiftEnd)
		lift = 1 - u * u
	else
		local k = c - CHARGER.SlamImpactAt
		local decay = math.exp(-6 * k)
		bounce = CHARGER.SlamBounce * decay * math.abs(math.sin(9 * k))
		flop = decay * math.sin(9 * k)
	end
	local gain = ctx.gain
	if lift > 0 then
		out.pelvis += Vector3.new(0, CHARGER.SlamLift * lift * gain, 0)
		addX(out, "trunk", CHARGER.SlamTrunk * lift * gain)
		addX(out, "hipR", CHARGER.SlamHip * lift * gain)
		addX(out, "hipL", CHARGER.SlamHip * lift * gain)
	end
	if bounce > 0 or flop ~= 0 then
		out.pelvis += Vector3.new(0, bounce * gain, 0)
		addX(out, "shoulderR", CHARGER.SlamArms * flop * gain)
		addX(out, "shoulderL", -CHARGER.SlamArms * flop * gain)
	end
end

--[[ How far a heal is, 0 to 1. A mannequin's goes round and round. ]]
function SurvivorPoseSelect.healShare(sub, now: number): number
	local seconds = math.max(sub.healSeconds, 0.05)
	local gone = now - sub.healSince
	return if sub.mannequin then gone % seconds / seconds else math.clamp(gone / seconds, 0, 1)
end

--[[ A medkit: the hands low, at the kit on the floor, until the roll is out of it, and
     back up to the arm. What goes round the arm is the pose's Motion, and this answers
     how much of it there is just now. The same shares of the time as the hands in first
     person (Weapon/HealPose), so that a teammate looks done when they are. ]]
local function buildHeal(sub, ctx, out): number
	local share = SurvivorPoseSelect.healShare(sub, ctx.now)
	local low = smoothstep(share / 0.12) * (1 - smoothstep((share - HEAL.Reach + 0.06) / 0.1))
	if ctx.key ~= "HealFriend" and low > 0 then
		addX(out, "shoulderR", HEAL.ReachArm * low)
		addX(out, "shoulderL", HEAL.ReachArm * 0.5 * low)
		addX(out, "waist", HEAL.ReachWaist * low)
	end
	return smoothstep((share - HEAL.From + 0.04) / 0.08) * (1 - smoothstep((share - HEAL.To) / 0.06))
end

--[[
	This frame's angles for `ctx.key`, written into `out` (a scratch table the
	caller owns). `ctx.base` is the compiled pose with its pelvis already
	fitted; `ctx.revive` the fitted DownedRevive while downed. Reduce Motion
	(`ctx.gain` 0.5) halves the motion and drops the jolts. The fits (fold,
	ledge, pitch) and the settle are the controller's, after this.
]]
function SurvivorPoseSelect.build(sub, ctx, out)
	table.clear(out)
	for field, value in ctx.base do
		out[field] = value
	end
	local key = ctx.key
	local now = ctx.now
	local t = now - ctx.keyStart
	local gain = ctx.gain

	if key == "Downed" then
		buildDowned(sub, ctx, out)
	elseif key == "ChargerPummel" then
		buildPummel(sub, ctx, out)
	elseif key == "JockeyRide" and ctx.kind == "R15" then
		local cf = ctx.rootCFrame
		local forward = sub.velocity:Dot(cf.LookVector)
		local right = sub.velocity:Dot(cf.RightVector)
		if sub.mannequin then
			--[[ A lineup mannequin stands still (PoseLineup), so the steering
			     it leans to is made up: at a Jockey's speed, its direction
			     going once round the body every ShowTurn seconds, so the lean
			     shows each way in turn. ]]
			local turn = TWO_PI * t / JOCKEY.ShowTurn
			forward = JOCKEY.ShowSpeed * math.cos(turn)
			right = JOCKEY.ShowSpeed * math.sin(turn)
		end
		out.waist += Vector3.new(
			-math.clamp(JOCKEY.LeanForward * forward, -JOCKEY.LeanMax, JOCKEY.LeanMax),
			0,
			-math.clamp(JOCKEY.LeanSide * right, -JOCKEY.LeanMax, JOCKEY.LeanMax)
		)
	end

	-- Ledge: the pull-up bends the legs and the final seconds weaken the kicks.
	local kickGain = 1
	if key == "Ledge" or key == "LedgeLate" then
		local p = sub.pull
		kickGain = 1 - p
		if SurvivorPoseSelect.finalSeconds(sub, now) then
			kickGain *= LEDGE.FinalKick
			out.trunk += Vector3.new(0, 0, LEDGE.Tremble * gain * math.sin(TWO_PI * LEDGE.TrembleHz * now))
		end
		if p > 0 then
			addX(out, "hipR", LEDGE.PullHip * p)
			addX(out, "hipL", LEDGE.PullHip * p)
			out.kneeR += LEDGE.PullKnee * p
			out.kneeL += LEDGE.PullKnee * p
		end
	end

	if HEAL_KEYS[key] then
		gain *= buildHeal(sub, ctx, out)
	end

	local rows = MOTION[key]
	if rows then
		local breath = if key == "Downed" and sub.blackAndWhite then DOWNED.BreathBW else nil
		applyMotion(out, rows, t, gain, kickGain, breath)
	end

	-- A hit's flinch: a quick jolt that dies away (none under Reduce Motion).
	local jolt = JOLT[key]
	if jolt and gain >= 1 and sub.hitAt > -math.huge then
		local k = math.exp(-(now - sub.hitAt) / jolt[3])
		if k > 0.001 then
			out.pelvis += Vector3.new(0, jolt[1] * k, 0)
			addX(out, "waist", jolt[2] * k)
		end
	end
	return out
end

--[[ The motion gain for this frame: 1, or REDUCED_GAIN under the player's
     Reduce Motion setting. Read once a frame by the controller. ]]
function SurvivorPoseSelect.motionGain(): number
	return if UiMotion.isReduced() then REDUCED_GAIN else 1
end

--[[ Keeps every elbow and knee bend inside 0..BEND_MAX after all the layers
     above and the controller's fold have been added. ]]
function SurvivorPoseSelect.clampBends(pose)
	for _, field in BEND_FIELDS do
		local value = pose[field]
		if typeof(value) == "number" then
			pose[field] = math.clamp(value, 0, BEND_MAX)
		end
	end
end

-- ── shots ───────────────────────────────────────────────────────────────────

--[[ WeaponFired reaches every client but the shooter (BallisticsService), so a
     teammate's shots arrive here; their direction aims the downed pistol. ]]
function SurvivorPoseSelect.onWeaponFired(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local shooter = payload.shooter
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") then
		return
	end
	local record = shots[shooter]
	if not record then
		record = { count = 0, at = 0, direction = nil }
		shots[shooter] = record
	end
	record.count += 1
	record.at = os.clock()
	record.direction = if typeof(payload.direction) == "Vector3" then payload.direction else nil
end

--[[ Connects the shot listener into the caller's trove. ]]
function SurvivorPoseSelect.start(trove)
	trove:connect(Remotes.Event.WeaponFired.OnClientEvent, SurvivorPoseSelect.onWeaponFired)
end

return SurvivorPoseSelect
