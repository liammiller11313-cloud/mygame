--!nonstrict
--[[
	InfectedPoser — the server's copy of a special, standing as the screens show it.

	A special with a file in Config/InfectedPoses is posed by code (Util/InfectedPose), by
	every screen for itself. The server judges every shot by its own copy of the body, so it
	poses that one too, by the same function from the same act and the same clock: a Charger
	that comes with its head down has it down here as well.

	It writes Motor6D.Transform in PreSimulation, after the Animator, whose clip goes on
	playing underneath. A Transform is not replicated, so this costs no bandwidth. C0 stays as
	it is: the brain raises no arms on a body this module draws (InfectedBrain:telegraph).

	A body whose rig cannot be posed is left to its clips and to the raised arms, as before.

	── WHETHER IT WORKS ────────────────────────────────────────────────────────
	Nothing in Roblox's documents says outright that a Transform written on the server moves
	the parts there, and if it did not, a shot at the head on the screen would hit nothing. So
	the first bodies of each kind are looked at while they are up: where is the head, and where
	does the pose have it? In Studio the Output says that they agree. If they do not, again and
	again, that kind is given back to its clips and its raised arms, here and on every screen
	(Attributes.Game.PosesOff), and moves as it did before it had poses.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local InfectedPose = require(Shared.Util.InfectedPose)
local InfectedPoses = require(Shared.Config.InfectedPoses)
local Support = require(script.Parent.Specials.Support)

local IA = Attributes.Infected
local GA = Attributes.Game

local InfectedPoser = {}

-- With nobody this near there is nobody to shoot at it, and no screen poses it either.
local FAR = 340
-- How often the stride is said again while the body walks, in seconds, and how soon after it
-- set off: a start is where two machines measure the ground most differently.
local STRIDE_EVERY = 1.5
local STRIDE_SOON = 0.4
-- The look at whether the parts follow: after so many seconds up and then every so many, how
-- near is right, how far off is wrong, and how often it has to be wrong to be believed.
local PROOF_AFTER = 1
local PROOF_EVERY = 0.4
local PROOF_OFF = 0.1
local DOUBT_OFF = 0.75
local DOUBTS = 5

local bodies: { [Model]: any } = {}
local connection: RBXScriptConnection? = nil
-- By kind: the parts follow; how often they were found elsewhere; and it is not posed any more.
local proven: { [string]: boolean } = {}
local doubts: { [string]: number } = {}
local givenUp: { [string]: boolean } = {}

local function letGo(entry: any)
	entry.record.brain.drawn = false
	for _, joint in entry.body.rest.joints do
		if joint.inst.Parent and joint.inst.Enabled then
			joint.inst.Transform = CFrame.identity
		end
	end
end

-- The kind has its clips back, on every screen as well, and so has whatever of it comes later.
local function giveUp(kind: string, off: number)
	givenUp[kind] = true
	for model, entry in bodies do
		if entry.record.kind == kind then
			bodies[model] = nil
			letGo(entry)
		end
	end
	local kinds = {}
	for name in givenUp do
		table.insert(kinds, name)
	end
	table.sort(kinds)
	Workspace:SetAttribute(GA.PosesOff, table.concat(kinds, ","))
	warn(
		string.format(
			"[SpecialPoses] %s: the server's head is %.2f studs from where the pose has it, so a shot at the "
				.. "head on the screen would miss. It moves by its clips again, as before alpha 70.",
			kind,
			off
		)
	)
end

local function prove(entry: any, dt: number)
	local kind = entry.record.kind
	if proven[kind] then
		return
	end
	entry.shownFor = (entry.shownFor or 0) + dt
	if entry.shownFor < PROOF_AFTER then
		return
	end
	entry.shownFor = PROOF_AFTER - PROOF_EVERY
	task.spawn(function()
		local want = InfectedPose.partAt(entry.body, "Head")
		RunService.PostSimulation:Wait()
		local head, root = nil, entry.record.root
		for _, joint in entry.body.rest.joints do
			if joint.name == "Head" and not joint.gone then
				head = joint.part
			end
		end
		if
			not want
			or not head
			or not head.Parent
			or not root.Parent
			or bodies[entry.record.model] ~= entry
		then
			return
		end
		local off = (root.CFrame:ToObjectSpace(head.CFrame).Position - want.Position).Magnitude
		if off <= PROOF_OFF then
			if not proven[kind] and RunService:IsStudio() then
				print(string.format("[SpecialPoses] %s: server and pose agree (%.2f studs)", kind, off))
			end
			proven[kind] = true
		elseif off > DOUBT_OFF and not proven[kind] and not givenUp[kind] then
			doubts[kind] = (doubts[kind] or 0) + 1
			if doubts[kind] >= DOUBTS then
				giveUp(kind, off)
			end
		end
	end)
end

local function stepBody(entry: any, now: number, dt: number)
	local record, body = entry.record, entry.body
	local model, root = record.model, record.root
	if not model.Parent or not root.Parent then
		return
	end
	if record.nearest > FAR and record.nearest < math.huge then
		if entry.shown then
			entry.shown = false
			InfectedPose.reset(body)
			for _, joint in body.rest.joints do
				joint.inst.Transform = CFrame.identity
			end
		end
		return
	end
	local whole = InfectedPose.sound(body)
	if (not whole or body.torn) and now >= (entry.askAt or 0) then
		entry.askAt = now + 0.25
		local fresh = InfectedPose.bind(model, body.kind, model:GetAttribute(IA.Seed) or 1)
		if fresh then
			entry.body, body, whole = fresh, fresh, true
			record.brain.drawn = true
		end
	end
	if not whole then
		if record.brain.drawn then
			letGo(entry)
		end
		return
	end
	entry.shown = true

	local act = model:GetAttribute(IA.Act)
	local walked = body.moving > 0
	InfectedPose.step(body, now, dt, root.CFrame, act, model:GetAttribute(IA.Gait), false)

	-- Say where in its stride it is: as it sets off, as an act begins, and now and then.
	local moving = body.moving > 0
	if moving and (not walked or act ~= entry.said or now >= entry.sayAt) then
		local settled = walked and act == entry.said
		entry.said, entry.sayAt = act, now + (if settled then STRIDE_EVERY else STRIDE_SOON)
		model:SetAttribute(IA.Stride, InfectedPose.mark(body))
	end

	local transforms = InfectedPose.solve(body)
	for index, joint in body.rest.joints do
		if not joint.gone then
			joint.inst.Transform = transforms[index]
		end
	end

	local foot = body.landed
	local sound = foot and body.landedIn.steps[foot]
	if sound then
		Support.playSound(sound, root)
	end
	prove(entry, dt)
end

local function step(dt: number)
	if next(bodies) == nil then
		return
	end
	local now = InfectedPose.clock(Workspace:FindFirstChild("Infected"), Workspace:GetServerTimeNow())
	for model, entry in bodies do
		local ok, err = xpcall(stepBody, function(problem)
			return debug.traceback(tostring(problem), 2)
		end, entry, now, dt)
		if not ok then
			bodies[model] = nil
			pcall(letGo, entry)
			warn(
				string.format("[InfectedPoser] %s is left to its clips: %s", tostring(entry.record.kind), err)
			)
		end
	end
end

--[[ Takes a special over, once its joints are all there and mended and its brain is made.
     True when it is posed from now on. `record` is InfectedService's. ]]
function InfectedPoser.add(record: any): boolean
	local model = record.model
	local kind = InfectedPoses.get(model:GetAttribute(IA.Poses) or record.kind)
	if not kind or givenUp[record.kind] then
		return false
	end
	local body, why = InfectedPose.bind(model, kind, model:GetAttribute(IA.Seed) or 1)
	if not body then
		if RunService:IsStudio() then
			warn(string.format("[SpecialPoses] %s is not posed: %s", record.kind, tostring(why)))
		end
		return false
	end
	bodies[model] = { record = record, body = body, sayAt = 0, said = nil, shown = false }
	record.brain.drawn = true
	if not connection then
		connection = RunService.PreSimulation:Connect(step)
	end
	return true
end

--[[ A body that is dead or gone. Nothing is put back: what is left of it falls from where it
     stood, and GoreService takes the joints in this very frame. ]]
function InfectedPoser.remove(model: Model)
	bodies[model] = nil
end

--[[ How it is posed right now, for the tests. ]]
function InfectedPoser.bodyOf(model: Model): any?
	local entry = bodies[model]
	return entry and entry.body
end

return InfectedPoser
