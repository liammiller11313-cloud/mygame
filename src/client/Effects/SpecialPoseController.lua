--!nonstrict
--[[
	SpecialPoseController — the special infected, moving as only each of them does.

	A special with a file in Config/InfectedPoses is posed here on this screen, joint by joint,
	by Util/InfectedPose: from what the server says it is doing (Attributes.Infected.Act), how
	far it has come over the ground and its own seed. The server poses its own copy the same
	way (Infected/InfectedPoser), so the head shown here is the head it judges a shot by.

	── WHO WRITES WHAT ─────────────────────────────────────────────────────────
	Motor6D.Transform, in PreSimulation: the one moment after the Animator has written its clip
	and before the parts are moved by it. The clip plays on underneath, and shows again when a
	body goes too far off or its rig cannot be posed. A frame is never left out while a body is
	posed, only the working out of it: the clip would flash through.

	InfectedPoseController asks `owns` and then keeps to the flinch, which goes into C0 and lies
	on top of this. A body this does not own is drawn as it always was, and so is every body of
	a kind that the server says is not posed here (Attributes.Game.PosesOff).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Device = require(Shared.Util.Device)
local InfectedPose = require(Shared.Util.InfectedPose)
local InfectedPoses = require(Shared.Config.InfectedPoses)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local IA = Attributes.Infected
local IDENTITY = CFrame.identity
local WATCHING = table.freeze({ Dead = true, Spectating = true })

local SpecialPoseController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

-- How far off a body is still posed, and from where on it is worked out only every so many
-- frames. A body that has come within the first is let go again a little further out.
local REACH, NEAR, STRIDE = 300, 110, 2
local EDGE = 1.08
local FADE = 0.2 -- seconds from its clip into its pose, and back
local RETRY = 0.25 -- a rig that is still arriving is asked about again
local GIVE_UP = 12
local LOOK_AGAIN = 1 -- how often it is asked whether the server has mended the rig since
local COOLDOWN = 5 -- after an error
local SAME = 1e-4

local bodies: { [Model]: any } = {}
local reported: { [string]: boolean } = {}

local function adoptDevice()
	REACH = Device.pick({ Mobile = 170, Tablet = 210 }, 300)
	NEAR = Device.pick({ Mobile = 45, Tablet = 60 }, 110)
	STRIDE = Device.pick({ Mobile = 3, Tablet = 3 }, 2)
end

local function flinches(model: Model): boolean
	local other: any = Registry.find("InfectedPoseController")
	return other ~= nil and typeof(other.isTurned) == "function" and other:isTurned(model)
end

--[[ What the clip has this joint at: what stands in it, unless that is what was put there last
     from here. ]]
local function clipOf(entry: any, index: number, inst: Motor6D): CFrame
	local held = inst.Transform
	local ours = entry.written[index]
	if ours and held:FuzzyEq(ours, SAME) then
		return entry.clip[index] or IDENTITY
	end
	entry.clip[index] = held
	return held
end

-- Its clip has it back.
local function release(entry: any)
	local body = entry.body
	if body and next(entry.written) then
		for index, joint in body.rest.joints do
			if joint.inst.Parent and joint.inst.Enabled then
				joint.inst.Transform = clipOf(entry, index, joint.inst)
			end
		end
	end
	table.clear(entry.written)
	table.clear(entry.clip)
	entry.weight = 0
	if body then
		InfectedPose.reset(body)
	end
end

local function bind(entry: any, now: number)
	if now < entry.askAt or entry.gaveUp then
		return
	end
	entry.askAt = now + RETRY
	local model = entry.model
	-- A flinch is in the joints: what they hold is not the rig.
	if flinches(model) then
		(Registry.find("InfectedPoseController") :: any):settle(model)
	end
	local seed = model:GetAttribute(IA.Seed)
	if type(seed) ~= "number" then
		return
	end
	local body, why = InfectedPose.bind(model, entry.kind, seed)
	if body then
		entry.body = body
		entry.root = RigUtil.getRoot(model)
		return
	end
	if now - entry.since > GIVE_UP then
		entry.gaveUp = true
		if RunService:IsStudio() and not reported[entry.kind.name] then
			reported[entry.kind.name] = true
			warn(
				string.format(
					"[SpecialPoses] %s is not posed on this screen: %s",
					entry.kind.name,
					tostring(why)
				)
			)
		end
	end
end

local function stepBody(entry: any, now: number, clock: number, dt: number, eye: Vector3, calm: boolean)
	local model = entry.model
	local body = entry.body
	if not body then
		bind(entry, now)
		return
	end
	local root = entry.root
	if not root or not root.Parent then
		return
	end
	if model:GetAttribute(IA.IsDead) == true then
		-- What falls falls from where it stood. The server takes the joints with the same word.
		bodies[model] = nil
		return
	end
	if not InfectedPose.sound(body) then
		release(entry)
		entry.body, entry.since, entry.askAt = nil, now, now
		return
	end

	local offset = root.Position - eye
	local distance = offset.Magnitude
	local reach = if entry.weight > 0 then REACH * EDGE else REACH
	local wanted = distance < reach and model:GetAttribute(IA.Gait) ~= "climb"
	if not wanted and entry.weight <= 0 then
		return
	end
	if entry.weight <= 0 then
		InfectedPose.reset(body)
	end
	local share = dt / FADE
	entry.weight = math.clamp(entry.weight + (if wanted then share else -share), 0, 1)
	if entry.weight <= 0 then
		release(entry)
		return
	end

	if now >= entry.lookAt and not flinches(model) then
		entry.lookAt = now + LOOK_AGAIN
		if InfectedPose.isStale(body) or (body.torn and InfectedPose.bind(model, entry.kind, body.whole)) then
			-- Mended since: the pose goes on, on the rig as it is now.
			release(entry)
			entry.body = nil
			entry.askAt = 0
			bind(entry, now)
			return
		end
	end

	local stride = model:GetAttribute(IA.Stride)
	if stride ~= entry.stride then
		entry.stride = stride
		if typeof(stride) == "Vector3" then
			InfectedPose.agree(body, stride)
		end
	end

	entry.waited += dt
	entry.skipped += 1
	-- A change of what it does is never left for the next frame.
	local act = model:GetAttribute(IA.Act)
	if
		entry.skipped >= STRIDE
		or distance < NEAR
		or act ~= body.text
		or entry.weight < 1
		or not body.started
	then
		InfectedPose.step(body, clock, entry.waited, root.CFrame, act, model:GetAttribute(IA.Gait), calm)
		InfectedPose.solve(body)
		entry.waited, entry.skipped = 0, 0
	end

	local transforms, written = body.transforms, entry.written
	local weight = entry.weight
	local eased = weight * weight * (3 - 2 * weight)
	for index, joint in body.rest.joints do
		if joint.gone then
			continue
		end
		local out = transforms[index]
		if weight < 1 then
			out = clipOf(entry, index, joint.inst):Lerp(out, eased)
		end
		joint.inst.Transform = out
		written[index] = out
	end
end

local function step(dt: number)
	if next(bodies) == nil then
		return
	end
	local camera = Workspace.CurrentCamera
	local character = player.Character
	-- From its own body, or from the camera while it watches somebody else's.
	local own = if WATCHING[Attributes.get(player, Attributes.Player.State, "")]
		then nil
		else character and character:FindFirstChild("HumanoidRootPart")
	local eye = if own then own.Position elseif camera then camera.CFrame.Position else nil
	if not eye then
		return
	end
	local now = os.clock()
	local clock = InfectedPose.clock(Workspace:FindFirstChild("Infected"), Workspace:GetServerTimeNow())
	local calm = UiMotion.isReduced()
	for model, entry in bodies do
		if not model.Parent then
			bodies[model] = nil
			continue
		end
		if now < entry.errorUntil then
			continue
		end
		local ok, err = xpcall(stepBody, function(problem)
			return debug.traceback(tostring(problem), 2)
		end, entry, now, clock, math.min(dt, 0.1), eye, calm)
		if not ok then
			entry.errorUntil = now + COOLDOWN
			pcall(release, entry)
			if not entry.warned then
				entry.warned = true
				warn(string.format("[SpecialPoseController] %s: %s", entry.kind.name, err))
			end
		end
	end
end

local function isOff(kind: any): boolean
	local off = Workspace:GetAttribute(Attributes.Game.PosesOff)
	return type(off) == "string"
		and type(kind) == "string"
		and table.find(string.split(off, ","), kind) ~= nil
end

local function track(model: Instance)
	if not model:IsA("Model") or bodies[model] or model:GetAttribute(IA.IsDead) == true then
		return
	end
	local kind = InfectedPoses.get(model:GetAttribute(IA.Poses) or model:GetAttribute(IA.Kind))
	if not kind or isOff(model:GetAttribute(IA.Kind)) then
		return
	end
	bodies[model] = {
		model = model,
		kind = kind,
		body = nil,
		root = nil,
		since = os.clock(),
		askAt = 0,
		gaveUp = false,
		weight = 0,
		written = {},
		clip = {},
		stride = nil,
		waited = 0,
		skipped = 0,
		lookAt = 0,
		errorUntil = 0,
		warned = false,
	}
end

--[[ Whether this body stands as this module has put it: InfectedPoseController then leaves its
     arms, its chest and its legs alone. ]]
function SpecialPoseController:owns(model: Model): boolean
	local entry = bodies[model]
	return entry ~= nil and entry.weight > 0
end

--[[ How it is posed right now, for the tests. ]]
function SpecialPoseController:bodyOf(model: Model): any?
	local entry = bodies[model]
	return entry and entry.body
end

function SpecialPoseController:init()
	adoptDevice()
	trove:add(Device.changed:connect(adoptDevice))
end

function SpecialPoseController:start()
	local function watch(folder: Instance)
		for _, child in folder:GetChildren() do
			track(child)
		end
		trove:connect(folder.ChildAdded, track)
		trove:connect(folder.ChildRemoved, function(child)
			bodies[child] = nil
		end)
	end
	local existing = Workspace:FindFirstChild("Infected")
	if existing then
		watch(existing)
	else
		-- InfectedService makes the folder with the first body, after this has started.
		local waiting: RBXScriptConnection
		waiting = Workspace.ChildAdded:Connect(function(child)
			if child.Name == "Infected" then
				waiting:Disconnect()
				watch(child)
			end
		end)
		trove:add(waiting)
	end
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.PosesOff), function()
		for model, entry in bodies do
			if isOff(model:GetAttribute(IA.Kind)) then
				bodies[model] = nil
				pcall(release, entry)
			end
		end
	end)
	trove:connect(RunService.PreSimulation, step)
end

function SpecialPoseController:destroy()
	for _, entry in bodies do
		pcall(release, entry)
	end
	table.clear(bodies)
	trove:destroy()
end

Registry.register("SpecialPoseController", SpecialPoseController)

return SpecialPoseController
