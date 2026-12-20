--!nonstrict
--[[
	SurvivorPoseController — teammates lie down, hang, and get pinned, on screen.

	Survivors are the players' own avatars, and the game ships no animations of
	its own (nobody on the project can publish one). So until now a downed,
	ledge-hanging or pinned teammate simply stood upright. This poses them from
	code: every frame, for every OTHER survivor (and every Studio mannequin from
	the Poses lineup), it works out the pose for their state and writes each
	joint's Transform.

	── WHO IS POSED, AND WHERE ─────────────────────────────────────────────────
	Each client poses everyone but itself (spec A1). Your own body is never
	posed: you see it in first person anyway, your own client simulates it so
	moving its torso through the joints would shove it, and the downed view has
	its own eye line already. The server poses nobody: Transform does not
	replicate, and nothing new goes over the network. Every input (state, pin,
	revive bar, shots, the Smoker's beam) is already replicated.

	── WHY PRESIMULATION, AND WHY EVERY FRAME ──────────────────────────────────
	The engine's Animator writes every animated joint's Transform after
	PreAnimation, and the engine applies Transforms in a batch after
	PreSimulation. So a write in PreSimulation is the last word for that frame,
	and anything written earlier is overwritten by Animate's walk and the
	weapon-hold clips that keep playing underneath. It writes every frame,
	throttled Animator frames included: skipping one flashes the idle pose.
	This is the repo's one PreSimulation connection (docs/ARCHITECTURE.md).

	It writes Transform only: never C0, C1, the parts, the attachments or any
	Animator or track property. Joints a pose does not own (the Jockey rider's
	legs) stay on the avatar's own animation.

	── BLENDING WITHOUT A POP ──────────────────────────────────────────────────
	Every change of pose cross-fades from what was last written. Leaving a pose
	fades to whatever the Animator is writing this frame (the live base), and
	the last frame writes exactly that, so the body lands on its walk or idle
	with no frame of rest pose in between (spec A7). Reading the live base
	needs care: if this frame's Transform still equals what we wrote last
	frame, the Animator did not write that joint, and the last real base is
	used instead.

	── WHAT IT NEVER POSES ─────────────────────────────────────────────────────
	A walrus, a turret gunner, anyone during a cutscene (all released at once),
	and any rig PoseRig refuses. A dead body this client saw alive is held lying
	where it fell instead of standing back up (the corpse hold).

	── STUDIO LOG ──────────────────────────────────────────────────────────────
	In Studio only, lines start [SurvivorPose]: the rig each body resolved to,
	any refusal, every change of pose, the first frame each body is written,
	and a one-off check that the writes actually show on the body.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EngineCompat = require(Shared.Util.EngineCompat)
local Enums = require(Shared.Enums)
local PoseRig = require(Shared.Util.PoseRig)
local Registry = require(Shared.Util.Registry)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)
local Trove = require(Shared.Util.Trove)
local SurvivorPoseFit = require(script.Parent.SurvivorPoseFit)
local SurvivorPoseSelect = require(script.Parent.SurvivorPoseSelect)

local PA = Attributes.Player
local STATE = Enums.SurvivorState
local FLAGS = SurvivorPoseConfig.Flags
local FIT = SurvivorPoseConfig.Fit
local BLEND = SurvivorPoseConfig.Blend
local POSES = SurvivorPoseConfig.Poses

local SurvivorPoseController = {}

local STUDIO_LOG = FLAGS.StudioLog and RunService:IsStudio()
local IS_STUDIO = RunService:IsStudio()
local IDENTITY = CFrame.identity
local EMPTY_SET = table.freeze({})

--[[ SurvivorService tags a dead survivor's body with this (SurvivorService.lua
     BODY_TAG) and takes it off when the body stops being a defib target, which
     is one of the corpse hold's release rules. ]]
local BODY_TAG = "FL_SurvivorBody"

--[[ The pin poses and the ledge poses, for choosing a transition (B4). ]]
local PIN_KEYS = table.freeze({
	HunterPin = true,
	HunterFend = true,
	SmokerDrag = true,
	SmokerHold = true,
	ChargerCarry = true,
	ChargerPummel = true,
	JockeyRide = true,
	Struggle = true,
})
local LEDGE_KEYS = table.freeze({ Ledge = true, LedgeLate = true })
local SMOKER_KEYS = table.freeze({ SmokerDrag = true, SmokerHold = true })
--[[ Poses whose body lies across the floor, hangs off a wall or rides the
     Charger: those take the local no-collide (A9), so a walker on this client
     does not trip over a body the server still holds upright. ]]
local NO_COLLIDE_ANCHORS = table.freeze({ floor = true, ledge = true, carry = true })
--[[ How long the landing settle (A7) runs before it is dropped: by then
     e^(-zeta * omega * t) is under 1%. ]]
local SETTLE_TIME = 0.8
--[[ The Studio landing check: how long a body must have been held at full
     weight before its drawn head is compared with the pose, and how close
     counts as landed. ]]
local LANDING_DELAY = 0.3
local LANDING_TOLERANCE = 0.05

local localPlayer = Players.LocalPlayer
local trove = Trove.new()
local bodies: { [Model]: any } = {}
local playerTroves: { [Player]: any } = {}
local compiled: { [string]: { [string]: any } } = { R6 = {}, R15 = {} }

-- ── helpers ─────────────────────────────────────────────────────────────────

local function log(format: string, ...)
	if STUDIO_LOG then
		print("[SurvivorPose] " .. string.format(format, ...))
	end
end

local function smoothstep(w: number): number
	return w * w * (3 - 2 * w)
end

local function inQuad(w: number): number
	return w * w
end

local function outCubic(w: number): number
	local u = 1 - w
	return 1 - u * u * u
end

local function hashName(name: string): number
	local h = 7
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 2147483647
	end
	return h
end

--[[ The config pose for a key, compiled for one rig kind once and reused. ]]
local function compiledFor(kind: string, key: string)
	local perKind = compiled[kind]
	if not perKind then
		perKind = {}
		compiled[kind] = perKind
	end
	local pose = perKind[key]
	if not pose and POSES[key] then
		pose = PoseRig.compile(POSES[key], kind)
		perKind[key] = pose
	end
	return pose
end

--[[ A copy of a compiled pose with its pelvis height replaced by a fit,
     reused while the fit does not change. ]]
local function withPelvisY(body, key: string, base, y: number)
	local cache = body.fitted[key]
	if cache and cache.y == y and cache.base == base then
		return cache.pose
	end
	local pose = table.clone(base)
	pose.pelvis = Vector3.new(base.pelvis.X, y, base.pelvis.Z)
	body.fitted[key] = { y = y, base = base, pose = pose }
	return pose
end

-- ── transitions (B4) ────────────────────────────────────────────────────────

local function plain(duration: number, ease, settle: boolean)
	return { duration = duration, easeA = ease, easeB = ease, settle = settle }
end

local function viaKey(duration: number, via: string, at: number, easeA, easeB, settle: boolean)
	return { duration = duration, via = via, viaAt = at, easeA = easeA, easeB = easeB, settle = settle }
end

--[[
	How a body moves from one pose to the next, as the B4 table has it: how
	long, through which keyframe, on which ease, and whether it lands with a
	settle. `nil` is standing (upright going in, released coming out).
]]
local function transitionFor(old: string?, new: string?)
	if new == nil then
		if old == "Downed" or old == "HunterPin" or old == "ChargerPummel" then
			return viaKey(BLEND.GetUp, BLEND.GetUpVia, BLEND.GetUpViaAt, smoothstep, outCubic, false)
		elseif old and LEDGE_KEYS[old] then
			local spec = plain(BLEND.LedgeUp, outCubic, false)
			spec.ledgeUp = true
			return spec
		elseif old and PIN_KEYS[old] then
			return plain(BLEND.UprightRelease, outCubic, false)
		end
		return plain(BLEND.Retarget, smoothstep, false)
	end
	if new == "Corpse" then
		if old == nil then
			return viaKey(
				BLEND.CorpseFromUpright,
				BLEND.ToDownedVia,
				BLEND.ToDownedViaAt,
				smoothstep,
				inQuad,
				true
			)
		end
		return plain(BLEND.ToCorpse, smoothstep, true)
	end
	if new == "Downed" then
		if old == nil then
			return viaKey(BLEND.ToDowned, BLEND.ToDownedVia, BLEND.ToDownedViaAt, smoothstep, inQuad, true)
		elseif LEDGE_KEYS[old] then
			return plain(BLEND.LedgeToDowned, smoothstep, true)
		elseif PIN_KEYS[old] then
			return plain(BLEND.PoseToDowned, smoothstep, true)
		end
		return plain(BLEND.Retarget, smoothstep, true)
	end
	if old == nil then
		if LEDGE_KEYS[new] then
			return plain(BLEND.ToLedge, smoothstep, false)
		elseif new == "HunterPin" or new == "HunterFend" then
			return plain(BLEND.ToHunter, inQuad, new == "HunterPin")
		elseif SMOKER_KEYS[new] then
			return plain(BLEND.ToSmoker, smoothstep, false)
		elseif new == "ChargerCarry" then
			return plain(BLEND.ToCarry, inQuad, false)
		elseif new == "JockeyRide" or new == "Struggle" then
			return plain(BLEND.ToUpper, smoothstep, false)
		end
	elseif LEDGE_KEYS[old] and LEDGE_KEYS[new] then
		return plain(BLEND.Retarget, smoothstep, false)
	elseif SMOKER_KEYS[old] and SMOKER_KEYS[new] then
		return plain(BLEND.SmokerSwap, smoothstep, false)
	elseif old == "ChargerCarry" and new == "ChargerPummel" then
		return plain(BLEND.CarryToPummel, inQuad, true)
	end
	return plain(BLEND.Retarget, smoothstep, new == "HunterPin")
end

-- ── the live base (A7) ──────────────────────────────────────────────────────

local function readThrottled(body): boolean
	local animator = body.animator
	if not animator or not body.throttleKnown then
		return false
	end
	return animator.EvaluationThrottled == true
end

--[[
	What the Animator wants this joint to be this frame. If the Transform still
	reads back what we wrote last frame (or the Animator says it reused last
	frame's pose), the Animator did not write it, and the last real value is the
	base. With no Animator at all the base is the rest pose.
]]
local function sampleBase(body, joint, throttled: boolean): CFrame
	if not body.animator then
		return IDENTITY
	end
	local current = joint.inst.Transform
	local last = body.written[joint]
	if last ~= nil and (throttled or current == last) then
		return body.base[joint] or IDENTITY
	end
	body.base[joint] = current
	return current
end

-- ── local side effects (A9) ─────────────────────────────────────────────────

--[[ Sets a property on this client and remembers what it was, but only when
     it is not already that: a value somebody else set is not ours to put back
     later. If somebody else has changed it since we set it (the Charger's
     carry rewrites collision groups on the server), theirs becomes the value
     to put back, and ours goes on again. ]]
local function hold(map, instance: Instance, property: string, value: any)
	local target = instance :: any
	local current = target[property]
	if current ~= value then
		map[instance] = current
		target[property] = value
	end
end

-- Puts back every value in `map`, but only where it still reads what we set.
local function release(map, property: string, value: any)
	for instance, original in map do
		local target = instance :: any
		if target.Parent and target[property] == value then
			target[property] = original
		end
	end
	table.clear(map)
end

local function applyEffects(body, rig, collide: boolean, back: boolean, gun: boolean)
	local fx = body.fx
	local model = body.model
	if collide then
		for _, joint in rig.joints do
			hold(fx.collide, joint.part1, "CollisionGroup", "Debris")
		end
	elseif next(fx.collide) then
		--[[ A body still PlatformStanding is mid-carry, and the server set its
		     groups on purpose: leave them. ]]
		if rig.humanoid.PlatformStand then
			table.clear(fx.collide)
		else
			release(fx.collide, "CollisionGroup", "Debris")
		end
	end

	local kit = if back then model:FindFirstChild("FL_CarriedBack") else nil
	if kit then
		for _, part in kit:GetDescendants() do
			if part:IsA("BasePart") then
				hold(fx.back, part, "LocalTransparencyModifier", 1)
			end
		end
	elseif not back then
		release(fx.back, "LocalTransparencyModifier", 1)
	end

	local hands = if gun then model:FindFirstChild("FL_CarriedHands") else nil
	if hands then
		for _, item in hands:GetDescendants() do
			if item:IsA("BasePart") then
				hold(fx.gun, item, "LocalTransparencyModifier", 1)
			elseif item.Name == "FL_Torch" and item:IsA("SpotLight") then
				hold(fx.torch, item, "Enabled", false)
			end
		end
	elseif not gun then
		release(fx.gun, "LocalTransparencyModifier", 1)
		release(fx.torch, "Enabled", false)
	end
end

--[[ The side effects for the pose a body is in (or still leaving): lying,
     hanging and carried bodies stop colliding locally, a lying body's back kit
     is hidden so it does not sink into the floor, a hanging body's gun and
     torch are hidden. Re-asserted every NoCollideEvery, and at once when the
     set changes. ]]
local function sideEffects(body, rig, now: number)
	local key = body.key or (body.trans and body.trans.fromKey)
	local base = if key then compiledFor(rig.kind, key) else nil
	local anchor = if base then base.anchor else nil
	local collide = FLAGS.LocalNoCollide and anchor ~= nil and NO_COLLIDE_ANCHORS[anchor] == true
	local back = FLAGS.HideBackKitLying and anchor == "floor"
	local gun = FLAGS.HideGunOnLedge and key ~= nil and LEDGE_KEYS[key] == true
	local fx = body.fx
	if collide == fx.collideOn and back == fx.backOn and gun == fx.gunOn and now < fx.next then
		return
	end
	fx.collideOn, fx.backOn, fx.gunOn = collide, back, gun
	fx.next = now + FIT.NoCollideEvery
	applyEffects(body, rig, collide, back, gun)
end

local function restoreEffects(body)
	local fx = body.fx
	if body.rig then
		applyEffects(body, body.rig, false, false, false)
	end
	fx.collideOn, fx.backOn, fx.gunOn = false, false, false
end

-- ── releasing and dropping ──────────────────────────────────────────────────

--[[ The gating release (A7): write the live base once on every joint we own,
     forget the pose, put the side effects back. Used for a walrus, a seat, a
     cutscene, a broken rig, an error and destroy(). ]]
local function releaseInstant(body)
	local rig = body.rig
	if rig and next(body.written) then
		local throttled = readThrottled(body)
		for joint in body.written do
			if joint.inst.Parent then
				joint.inst.Transform = sampleBase(body, joint, throttled)
			end
		end
	end
	table.clear(body.written)
	table.clear(body.base)
	body.key = nil
	body.trans = nil
	body.settleFrom = nil
	if body.corpse then
		body.corpse = nil
		body.corpseSpent = true
	end
	restoreEffects(body)
	SurvivorPoseFit.resetPose(body.fit)
end

--[[ A body leaving (character removed or replaced, mannequin untagged):
     dropped without writing a joint (A11). A mannequin that is still standing
     gets its local side effects back. ]]
local function dropBody(model: Instance)
	local body = bodies[model]
	if not body then
		return
	end
	bodies[model] = nil
	body.trove:destroy()
	if model.Parent and body.rig then
		pcall(restoreEffects, body)
	end
end

-- ── subjects ────────────────────────────────────────────────────────────────

--[[ A joint (or GoreService's ragdoll socket) appearing or disappearing in the
     body proper. Accessories and the carried gun and kit are not the body. ]]
local function isBodyJoint(instance: Instance): boolean
	local joint = instance:IsA("Motor6D")
		or instance:IsA("AnimationConstraint")
		or (instance.Name == "FL_Ragdoll" and instance:IsA("BallSocketConstraint"))
	if not joint or instance:FindFirstAncestorWhichIsA("Accoutrement") then
		return false
	end
	return not instance:FindFirstAncestor("FL_CarriedHands")
		and not instance:FindFirstAncestor("FL_CarriedBack")
end

local function markDirty(body)
	body.dirty = true
	body.refusedHard = false
	body.resolveNext = 0
	body.resolveFirst = os.clock()
end

local function addBody(model: Instance, player: Player?, mannequin: boolean)
	if bodies[model] or not model:IsA("Model") then
		return
	end
	if localPlayer and (player == localPlayer or model == localPlayer.Character) then
		return
	end
	local seed = if player then player.UserId else hashName(model.Name)
	local body = {
		model = model,
		player = player,
		mannequin = mannequin,
		name = if player then player.Name else model.Name,
		trove = Trove.new(),
		rig = nil,
		refusal = nil,
		refusedHard = false,
		dirty = false,
		resolveFirst = os.clock(),
		resolveNext = 0,
		animator = nil,
		throttleKnown = false,
		sub = SurvivorPoseSelect.newSubject(model, player, mannequin, seed),
		fit = SurvivorPoseFit.newState(seed),
		key = nil,
		keyStart = 0,
		trans = nil,
		settleFrom = nil,
		written = {},
		base = {},
		scratch = {},
		ctx = {},
		fitted = {},
		baseFrame = nil,
		corpse = nil,
		corpseSpent = false,
		seenAlive = false,
		wasDead = false,
		fx = {
			collide = {},
			back = {},
			gun = {},
			torch = {},
			collideOn = false,
			backOn = false,
			gunOn = false,
			next = 0,
		},
		errorUntil = 0,
		warned = false,
		loggedPosing = false,
		landed = false,
		fullSince = nil,
	}
	body.trove:connect(model.AncestryChanged, function()
		if not model:IsDescendantOf(game) then
			dropBody(model)
		end
	end)
	body.trove:connect(model.DescendantAdded, function(descendant)
		if isBodyJoint(descendant) then
			markDirty(body)
		end
	end)
	body.trove:connect(model.DescendantRemoving, function(descendant)
		if isBodyJoint(descendant) then
			markDirty(body)
		end
	end)
	bodies[model] = body
end

local function watchPlayer(player: Player)
	if player == localPlayer or playerTroves[player] then
		return
	end
	local watch = Trove.new()
	playerTroves[player] = watch
	watch:connect(player.CharacterAdded, function(character)
		addBody(character, player, false)
	end)
	watch:connect(player.CharacterRemoving, function(character)
		dropBody(character)
	end)
	if player.Character then
		addBody(player.Character, player, false)
	end
end

local function unwatchPlayer(player: Player)
	local watch = playerTroves[player]
	if watch then
		playerTroves[player] = nil
		watch:destroy()
	end
	for model, body in bodies do
		if body.player == player then
			dropBody(model)
		end
	end
end

local function addMannequin(instance: Instance)
	addBody(instance, nil, true)
end

-- ── gating (A8) and the rig (A3) ────────────────────────────────────────────

local function cutsceneRunning(): boolean
	local cutscene = Registry.find("CutsceneController")
	if cutscene and typeof(cutscene.isRunning) == "function" and cutscene:isRunning() then
		return true
	end
	return Workspace:GetAttribute(Attributes.Game.CampaignState) == "Cutscene"
end

local function gateOf(body, cutscene: boolean): string?
	if cutscene then
		return "cutscene"
	end
	if body.player and Attributes.get(body.player, PA.IsWalrus, false) == true then
		return "walrus"
	end
	if body.rig and body.rig.humanoid.SeatPart ~= nil then
		return "seated"
	end
	return nil
end

-- A refusal that means "still arriving": retried for a while before it sticks.
local function retryable(reason: string?): boolean
	return reason ~= nil and (string.sub(reason, 1, 8) == "missing " or string.sub(reason, 1, 3) == "no ")
end

local function sameJoints(a, b): boolean
	if #a.joints ~= #b.joints or a.root ~= b.root or a.humanoid ~= b.humanoid then
		return false
	end
	local seen = {}
	for _, joint in a.joints do
		seen[joint.inst] = joint.part1
	end
	for _, joint in b.joints do
		if seen[joint.inst] ~= joint.part1 then
			return false
		end
	end
	return true
end

--[[ The body's rig, resolving it when new or dirty. An incomplete rig is
     retried every ResolveRetry for ResolveGiveUp; any other refusal sticks
     until a joint is added or removed. Each verdict is logged once. ]]
local function ensureRig(body, now: number)
	if body.rig and not body.dirty then
		return body.rig
	end
	if body.refusedHard and not body.dirty then
		return nil
	end
	if now < body.resolveNext then
		return nil
	end
	body.dirty = false
	local rig, reason = PoseRig.resolve(body.model)
	if not rig then
		if body.rig then
			releaseInstant(body)
			body.rig = nil
		end
		if retryable(reason) and now - body.resolveFirst < FIT.ResolveGiveUp then
			body.resolveNext = now + FIT.ResolveRetry
		else
			body.refusedHard = true
			if reason ~= body.refusal then
				body.refusal = reason
				log("%s: refused (%s)", body.name, tostring(reason))
			end
		end
		return nil
	end
	body.refusal = nil
	if body.rig and sameJoints(body.rig, rig) then
		return body.rig
	end
	if body.rig then
		releaseInstant(body)
	end
	body.rig = rig
	body.animator = nil
	log("%s: %s %s, %d joints", body.name, rig.kind, rig.jointType, #rig.joints)
	return rig
end

-- ── poses solved at the root (via keyframes, the ledge climb) ───────────────

--[[ A root-anchored pose (Buckle, Kneel, KneeOnLip) solved where the body
     stands now, with the raise-only limb clamp. ]]
local function rootPose(body, rig, key: string, now: number)
	local base = compiledFor(rig.kind, key)
	if not base then
		return nil
	end
	local root = rig.root
	local rootCFrame = root.CFrame
	local scale = PoseRig.scale(rig)
	local floorY = SurvivorPoseFit.floorY(body.fit, root, 3 * scale, scale, now)
	local frame = SurvivorPoseFit.floorFrame(rootCFrame.Position, floorY, SurvivorPoseFit.yawOf(rootCFrame))
	local y = SurvivorPoseFit.fitted(body.fit, rig, key, base, frame, rootCFrame, floorY, true)
	return PoseRig.solve(rig, withPelvisY(body, key, base, y), frame, rootCFrame)
end

-- ── the corpse hold (A10) ───────────────────────────────────────────────────

--[[
	Freezes a dying body's pose frame in the world. The frame is the one it was
	posed in if that was on the floor; otherwise (and for a body that was
	standing) the floor frame under its root right now. The ground pitch and
	the wall fold are measured once, here. Refused, returning false, when the
	root has already toppled more than CorpseFirstSeenTilt: then it is too late
	to catch the body before it falls.
]]
local function startCorpse(body, rig, now: number): boolean
	local root = rig.root
	local rootCFrame = root.CFrame
	if math.deg(math.acos(math.clamp(rootCFrame.UpVector.Y, -1, 1))) > FIT.CorpseFirstSeenTilt then
		return false
	end
	local scale = PoseRig.scale(rig)
	local base = compiledFor(rig.kind, "Corpse")
	local current = if body.key then compiledFor(rig.kind, body.key) else nil
	local frame = body.baseFrame
	if not (current and frame and (current.anchor == "floor" or current.anchor == "root")) then
		local floorY = SurvivorPoseFit.floorY(body.fit, root, 3 * scale, scale, now)
		frame = SurvivorPoseFit.floorFrame(rootCFrame.Position, floorY, SurvivorPoseFit.yawOf(rootCFrame))
	end
	local floorY = frame.Y
	local y = PoseRig.floorFit(rig, base, frame, rootCFrame, floorY, false)
	local pose = withPelvisY(body, "Corpse", base, y)
	local frames = PoseRig.fk(rig, PoseRig.solve(rig, pose, frame, rootCFrame), rootCFrame)
	local probeState = SurvivorPoseFit.newState(0)
	local hipLocal = pose.pelvis * scale
	local pitch, feet, head =
		SurvivorPoseFit.ground(probeState, rig, frames, frame, frame * hipLocal, floorY, scale, now, 0, true)
	body.corpse = {
		frame = SurvivorPoseFit.pitched(frame, hipLocal, pitch),
		pelvisY = y,
		feet = feet,
		head = head,
		origin = frame.Position,
		sawDead = false,
		sawTag = false,
	}
	return true
end

--[[ Whether a held corpse stays held this frame. A mannequin lets go when its
     state leaves Dead. A real player's never goes by FL_State (Healthy is
     published before the respawn replaces the body, so that would stand the
     corpse up for a frame): it lets go when the Humanoid comes back above zero
     health, when the survivor-body tag comes off, or when the root has drifted
     CorpseMaxDrift from where it fell. A disabled joint and a replaced
     character are handled before this is asked. ]]
local function corpseHolds(body, rig): boolean
	if body.mannequin then
		return body.sub.state == STATE.Dead
	end
	local corpse = body.corpse
	if rig.humanoid.Health <= 0 then
		corpse.sawDead = true
	elseif corpse.sawDead then
		return false
	end
	if CollectionService:HasTag(body.model, BODY_TAG) then
		corpse.sawTag = true
	elseif corpse.sawTag then
		return false
	end
	return (rig.root.Position - corpse.origin).Magnitude <= FIT.CorpseMaxDrift
end

--[[ The pose this body should be in now: the corpse hold first, then the
     state table in SurvivorPoseSelect. ]]
local function chooseKey(body, rig, now: number): string?
	local sub = body.sub
	if SurvivorPoseSelect.isAlive(sub) then
		body.seenAlive = true
	end
	if body.corpse then
		if corpseHolds(body, rig) then
			return "Corpse"
		end
		body.corpse = nil
		body.corpseSpent = true
		return nil
	end
	if sub.state == STATE.Dead then
		if not body.wasDead then
			body.wasDead = true
			local hold = FLAGS.HoldCorpse and body.seenAlive and not body.corpseSpent
			if hold and startCorpse(body, rig, now) then
				return "Corpse"
			end
		end
		return nil
	end
	body.wasDead = false
	body.corpseSpent = false
	return SurvivorPoseSelect.key(sub, body.key, rig.humanoid, now)
end

-- ── changing pose ───────────────────────────────────────────────────────────

--[[ Starts the transition into `key` (nil to stand back up): a snapshot of
     what was last written, the via keyframe solved once where the body stands,
     and the settle scheduled for when it lands. ]]
local function changeKey(body, rig, key: string?, now: number)
	local old = body.key
	log("%s: %s -> %s", body.name, old or "upright", key or "upright")
	local spec = transitionFor(old, key)
	SurvivorPoseFit.resetPose(body.fit)
	local trans = {
		from = table.clone(body.written),
		t = 0,
		duration = math.max(spec.duration, 1e-3),
		via = nil,
		viaAt = spec.viaAt or 0,
		easeA = spec.easeA,
		easeB = spec.easeB,
		ledgeUp = spec.ledgeUp == true,
		fromKey = old,
	}
	if spec.via and trans.viaAt > 0 and trans.viaAt < 1 then
		trans.via = rootPose(body, rig, spec.via, now)
	end
	body.trans = trans
	body.key = key
	body.keyStart = now
	body.settleFrom = if spec.settle then now + spec.duration else nil
	body.fullSince = nil
end

-- ── the target for this frame ───────────────────────────────────────────────

--[[
	The Transforms the current pose wants this frame, and the joints it owns.
	Works out the frame for the pose's anchor (A5), the fitted pelvis, this
	frame's angles from SurvivorPoseSelect, the ledge IK, the ground pitch and
	wall fold for a downed body, and the landing settle.
]]
local function buildTarget(body, rig, now: number, dt: number, gain: number)
	local key = body.key
	if not key then
		return nil, EMPTY_SET
	end
	local kind = rig.kind
	local base = compiledFor(kind, key)
	local root = rig.root
	local rootCFrame = root.CFrame
	local scale = PoseRig.scale(rig)
	local sub = body.sub
	local fit = body.fit
	local pose = body.scratch
	local ctx = body.ctx
	ctx.key = key
	ctx.kind = kind
	ctx.now = now
	ctx.dt = dt
	ctx.keyStart = body.keyStart
	ctx.gain = gain
	ctx.rootCFrame = rootCFrame
	ctx.rootPosition = rootCFrame.Position
	ctx.revive = nil
	ctx.base = base
	ctx.frame = rootCFrame

	local frame, overrides = nil, nil
	local corpse = body.corpse
	if key == "Corpse" and corpse then
		-- Held where it fell: no motion, re-solved against the toppling root.
		table.clear(pose)
		for field, value in withPelvisY(body, "Corpse", base, corpse.pelvisY) do
			pose[field] = value
		end
		SurvivorPoseFit.applyFold(pose, corpse.feet, corpse.head)
		frame = corpse.frame
	elseif base.anchor == "ledge" then
		SurvivorPoseSelect.build(sub, ctx, pose)
		local tremble = if SurvivorPoseSelect.finalSeconds(sub, now) then gain else 0
		local progress = math.clamp(sub.progress, 0, 1)
		frame, overrides =
			SurvivorPoseFit.ledgePose(fit, rig, root, key, base, pose, progress, now, tremble, gain)
	elseif base.anchor == "carry" then
		frame = SurvivorPoseFit.carryFrame(sub.partner, root)
		ctx.frame = frame
		SurvivorPoseSelect.build(sub, ctx, pose)
	else
		local floorY = SurvivorPoseFit.floorY(fit, root, 3 * scale, scale, now)
		local yaw = SurvivorPoseFit.yawOf(rootCFrame)
		if base.face == "partner" then
			local partner = sub.partner
			local bearing = if partner
				then SurvivorPoseFit.bearing(rootCFrame.Position, partner.Position)
				else nil
			yaw = SurvivorPoseFit.turnToward(fit, bearing or yaw, dt)
		end
		local flat = SurvivorPoseFit.floorFrame(rootCFrame.Position, floorY, yaw)
		body.baseFrame = flat
		-- Floor poses are fitted to the floor; full-body standing poses get the limb clamp.
		if base.anchor == "floor" or base.mask == "full" then
			local raiseOnly = base.anchor ~= "floor"
			local y = SurvivorPoseFit.fitted(fit, rig, key, base, flat, rootCFrame, floorY, raiseOnly)
			ctx.base = withPelvisY(body, key, base, y)
		end
		if key == "Downed" then
			local revive = compiledFor(kind, "DownedRevive")
			local y =
				SurvivorPoseFit.fitted(fit, rig, "DownedRevive", revive, flat, rootCFrame, floorY, false)
			ctx.revive = withPelvisY(body, "DownedRevive", revive, y)
		end
		ctx.frame = flat
		SurvivorPoseSelect.build(sub, ctx, pose)
		frame = flat
		if key == "Downed" then
			local frames = nil
			if SurvivorPoseFit.probeDue(fit, now) then
				frames = PoseRig.fk(rig, PoseRig.solve(rig, pose, flat, rootCFrame), rootCFrame)
			end
			local hipLocal = pose.pelvis * scale
			local pitch, feet, head =
				SurvivorPoseFit.ground(fit, rig, frames, flat, flat * hipLocal, floorY, scale, now, dt, false)
			SurvivorPoseFit.applyFold(pose, feet, head)
			frame = SurvivorPoseFit.pitched(flat, hipLocal, pitch)
		end
	end

	-- The landing settle (A7): a small bounce of the trunk as the body lands.
	if body.settleFrom and gain >= 1 then
		local t = math.max(0, now - body.settleFrom)
		if t > SETTLE_TIME then
			body.settleFrom = nil
		else
			local omega, zeta = BLEND.SettleOmega, BLEND.SettleZeta
			local g = math.exp(-zeta * omega * t) * math.cos(omega * t * math.sqrt(1 - zeta * zeta))
			pose.trunk += Vector3.new(BLEND.SettleTrunk * g, 0, 0)
			pose.pelvis += Vector3.new(0, BLEND.SettlePelvis * g, 0)
		end
	end
	SurvivorPoseSelect.clampBends(pose)
	return PoseRig.solve(rig, pose, frame, rootCFrame, overrides), PoseRig.maskSet(rig, base.mask)
end

-- ── writing ─────────────────────────────────────────────────────────────────

--[[
	Studio only, once per body: does the body on screen match what was written?
	A frame after a write, the engine has placed every part from it, so the
	head should sit exactly where the pose put it. If it does not, something is
	rewriting Transform after PreSimulation and no pose will show; the line
	says so plainly rather than leaving a tester to wonder.

	Measured from the pelvis part rather than the root, because both come out
	of the same joint solve: a remote body's root can already have been moved
	on toward its next network position by the time this runs, which would read
	as a miss on any body being dragged.
]]
local function checkLanding(body, rig, now: number)
	if body.landed or not STUDIO_LOG or body.trans or not body.key then
		return
	end
	local base = compiledFor(rig.kind, body.key)
	if base.mask ~= "full" then
		return
	end
	body.fullSince = body.fullSince or now
	if now - body.fullSince < LANDING_DELAY then
		return
	end
	local pelvisName = PoseRig.partNames(rig)
	local head, pelvis = nil, nil
	local transforms = {}
	for joint, value in body.written do
		transforms[joint.name] = value
		if joint.name == "Head" then
			head = joint.part1
		elseif joint.name == pelvisName then
			pelvis = joint.part1
		end
	end
	if not head or not pelvis then
		return
	end
	body.landed = true
	local frames = PoseRig.fk(rig, transforms, rig.root.CFrame)
	local expected = if frames.Head and frames[pelvisName]
		then frames[pelvisName]:PointToObjectSpace(frames.Head.Position)
		else nil
	local actual = pelvis.CFrame:PointToObjectSpace(head.Position)
	local off = if expected then (expected - actual).Magnitude else math.huge
	if off <= LANDING_TOLERANCE then
		log("%s: writes land (%s: head within %.2f of the pose)", body.name, body.key, off)
	else
		log(
			"%s: writes NOT landing (%s: head %.2f studs from the pose; something rewrites Transform after PreSimulation)",
			body.name,
			body.key,
			off
		)
	end
end

--[[
	Blends and writes every joint the body owns this frame (A7). A joint in the
	pose's mask goes to the pose; a joint leaving it (or every joint, on a
	release) goes to the live base. During a transition each joint runs from
	its snapshot, through the via keyframe if there is one, to that target.
	The last frame of a transition writes the target exactly and lets go of
	the joints the new pose does not own.
]]
local function blendWrite(body, rig, target, mask, now: number, dt: number)
	checkLanding(body, rig, now)
	local trans = body.trans
	local throttled = readThrottled(body)
	local w = 1
	local source = nil
	if trans then
		w = math.min(trans.t / trans.duration, 1)
		-- Off the ledge: the climb starts from the knee-on-lip keyframe at the new root.
		if trans.ledgeUp then
			source = rootPose(body, rig, BLEND.LedgeUpFrom, now)
		end
	end
	local written = body.written
	local count = 0
	for _, joint in rig.joints do
		local name = joint.name
		local inMask = mask[name] == true
		if not inMask and written[joint] == nil then
			continue
		end
		local b = sampleBase(body, joint, throttled)
		local destination = if inMask and target then target[name] or b else b
		local out = destination
		if trans then
			local from = (if source then source[name] else trans.from[joint]) or b
			local via = if trans.via then trans.via[name] else nil
			if via then
				if w < trans.viaAt then
					out = from:Lerp(via, trans.easeA(w / trans.viaAt))
				else
					out = via:Lerp(destination, trans.easeB((w - trans.viaAt) / (1 - trans.viaAt)))
				end
			else
				out = from:Lerp(destination, trans.easeA(w))
			end
		end
		joint.inst.Transform = out
		written[joint] = out
		count += 1
	end
	if count > 0 and not body.loggedPosing then
		body.loggedPosing = true
		log("%s: posing %s, writing %d joints", body.name, body.key or "release", count)
	end
	if trans then
		if w >= 1 then
			body.trans = nil
			for _, joint in rig.joints do
				if not mask[joint.name] then
					written[joint] = nil
					body.base[joint] = nil
				end
			end
		else
			trans.t += dt
		end
	end
end

-- ── the frame ───────────────────────────────────────────────────────────────

local function stepBody(body, now: number, dt: number, cutscene: boolean, gain: number)
	local gate = gateOf(body, cutscene)
	if gate then
		if next(body.written) then
			log("%s: %s -> upright (%s)", body.name, body.key or "release", gate)
			releaseInstant(body)
		end
		return
	end
	local rig = ensureRig(body, now)
	if not rig then
		return
	end
	local valid, why = PoseRig.valid(rig)
	if not valid then
		if next(body.written) then
			log("%s: %s -> upright (%s)", body.name, body.key or "release", tostring(why))
			releaseInstant(body)
		end
		markDirty(body)
		return
	end
	if not body.animator or body.animator.Parent == nil then
		body.animator = rig.humanoid:FindFirstChildOfClass("Animator")
		body.throttleKnown = body.animator ~= nil and EngineCompat.has(body.animator, "EvaluationThrottled")
	end

	SurvivorPoseSelect.observe(body.sub, rig, now, dt)
	local key = chooseKey(body, rig, now)
	if key ~= body.key then
		changeKey(body, rig, key, now)
	end
	if not body.key and not body.trans then
		if body.fx.collideOn or body.fx.backOn or body.fx.gunOn then
			sideEffects(body, rig, now)
		end
		return
	end
	local target, mask = buildTarget(body, rig, now, dt, gain)
	blendWrite(body, rig, target, mask, now, dt)
	sideEffects(body, rig, now)
end

local function traceback(err: any): string
	return if IS_STUDIO then debug.traceback(tostring(err), 2) else tostring(err)
end

--[[ A body whose step threw: released at once, warned about once, and left
     alone for ErrorCooldown before it is tried again from scratch. ]]
local function fail(body, err: string, now: number)
	body.errorUntil = now + FIT.ErrorCooldown
	pcall(releaseInstant, body)
	if not body.warned then
		body.warned = true
		warn(
			string.format(
				"[SurvivorPose] %s: error, not posed for %g s: %s",
				body.name,
				FIT.ErrorCooldown,
				err
			)
		)
	end
end

local function step(deltaTime: number)
	local now = os.clock()
	local dt = math.clamp(deltaTime, 0, BLEND.DtMax)
	local cutscene = cutsceneRunning()
	local gain = SurvivorPoseSelect.motionGain()
	for _, body in bodies do
		if now < body.errorUntil then
			continue
		end
		local ok, err = xpcall(stepBody, traceback, body, now, dt, cutscene, gain)
		if not ok then
			fail(body, err, now)
		end
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function SurvivorPoseController:init() end

function SurvivorPoseController:start()
	if not FLAGS.Enabled then
		return
	end
	SurvivorPoseSelect.start(trove)
	trove:connect(Players.PlayerAdded, watchPlayer)
	trove:connect(Players.PlayerRemoving, unwatchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	local tag = Attributes.PoseMannequinTag
	trove:connect(CollectionService:GetInstanceAddedSignal(tag), addMannequin)
	trove:connect(CollectionService:GetInstanceRemovedSignal(tag), dropBody)
	for _, instance in CollectionService:GetTagged(tag) do
		addMannequin(instance)
	end
	trove:connect(RunService.PreSimulation, step)
end

function SurvivorPoseController:destroy()
	for model, body in bodies do
		pcall(releaseInstant, body)
		dropBody(model)
	end
	for player in playerTroves do
		unwatchPlayer(player)
	end
	trove:destroy()
end

Registry.register("SurvivorPoseController", SurvivorPoseController)

return SurvivorPoseController
