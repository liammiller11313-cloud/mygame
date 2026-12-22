--!strict
--[[
	StandInJoints — the joints of an avatar's copy, on whichever of Roblox's two
	kinds it is built: finding them, and turning one on top of its clip.

	── WHY ─────────────────────────────────────────────────────────────────────
	The escape puts everybody's own avatar in the helicopter, as a copy on this
	screen (CutsceneController's stand-ins), and moves a few of its joints
	itself: the arms up at a high door, a door sitter's outer arm in at the
	shoulder, and its knees and neck in the last shot. It used to look for
	Motor6Ds and turn them by their C0. Roblox's Avatar Joint Upgrade builds an
	R15 avatar on AnimationConstraints instead (each with a BallSocketConstraint
	beside it, for physics): not a Motor6D among them, and a C0 that can be read
	but not written, which is an error. So every such avatar was taken for a body
	with no joints and refused: a teammate was never seen in the helicopter, and
	you were only because your own real body boards when it will not copy. R6
	avatars, and bodies saved with Motor6Ds, still have those. A team can be some
	of each, and nothing outside this file asks which is which.

	── ONE TURN, MADE TWO WAYS ─────────────────────────────────────────────────
	Both kinds hold a part at

	    parent.CFrame * C0 * Transform * C1:Inverse()

	C0 and C1 being where the joint sits in the two parts (an
	AnimationConstraint keeps them on its two attachments) and Transform the
	clip's, which the Animator writes. A turn about a point of the parent hangs
	the joint from C0' = turn * C0 instead. On a Motor6D that is written as it
	is, to C0, as it always was. On an AnimationConstraint the same picture is
	layered into Transform, in front of the clip's:

	    Transform' = C0:Inverse() * C0' * Transform

	(Never by moving the attachments: Roblox fits every clip to the body by
	them, and rebuilds the rig when one moves.)

	── WHEN, AND ON TOP OF WHAT ────────────────────────────────────────────────
	A C0 is on the screen in the frame it is written. A Transform is not: the
	Animator writes its own after PreAnimation, and the parts go by whatever is
	there after PreSimulation. So a turn asked for in a render step is kept, and
	written in PreSimulation, once a frame, as the last word for that frame; it
	is seen in the next one (`late`, which CutsceneController allows for).

	And it goes on top of the clip's own Transform every time, never on what was
	last written here, or an arm would wind itself round and round. The Animator
	does not write every joint every frame: not one its clips do not move, not
	while no clip plays (a hop and a standing place play none), not once the last
	has faded out, and not in a frame it skips to save time (EvaluationThrottled).
	In all of those the joint still holds what was written here last, and that is
	how they are told: a Transform that has changed since is the Animator's, and
	is what the turn goes on from then; one that has not is ours, and the turn
	goes on what was under it before. The joint is asked, not
	Animator.EvaluationThrottled, which speaks for the whole body and only for
	the last of those cases.

	A turn that comes to nothing, and destroy() for every joint, puts the joint
	back exactly as its clip has it and lets go of it.

	── FROM REST ───────────────────────────────────────────────────────────────
	An AnimationConstraint's Transform is saved with it and a Motor6D's is not,
	so Clone() brings the one along and leaves the other behind. A copy of
	somebody caught mid-stride (or held in a pose by SurvivorPoseController)
	would keep that pose in every joint no clip of its own moves, so new() puts
	them all to rest first, as a Motor6D copy starts.
	It also has them hold their parts exactly (IsKinematic), whatever the real
	body's were doing: one held by forces would trail behind a copy that is
	moved by its root every frame.
]]

local RunService = game:GetService("RunService")

local StandInJoints = {}
StandInJoints.__index = StandInJoints

--[[ What every one of CarryVisualService's mounts is called by (the gun in the
     hands, the kit on the back): carried, not the body's own. ]]
local CARRIED_PREFIX = "FL_Carried"
-- A turn this near to none is none: the float noise left by arms come back down.
local NO_TURN = 1e-5
--[[ How near a Transform has to read to what was last written here to be that
     still: far over any rounding between the two, far under anything the eye
     could see. ]]
local OURS = 1e-4

-- What a joint of the body can be found to be, as describe() says them.
local STATES = table.freeze({ "working", "switched off", "missing a part" })

--[[ One joint of the body: the joint itself (`inst`) and its kind; its parts,
     the parent first; where it sits in each at rest (`c0`, `c1`); and for an
     AnimationConstraint the turn it is asked for (`offset`, in front of its
     clip's Transform), what was last written for it and the clip's own
     Transform under that. ]]
export type Joint = {
	inst: any,
	kind: string,
	part0: BasePart,
	part1: BasePart,
	c0: CFrame,
	c1: CFrame,
	turned: boolean,
	offset: CFrame?,
	written: CFrame?,
	base: CFrame,
}

export type StandInJoints = typeof(setmetatable(
	{} :: {
		list: { Joint },
		late: boolean,
		_moving: { [Joint]: boolean },
		_connection: RBXScriptConnection?,
		_gone: boolean,
	},
	StandInJoints
))

--[[ Whose `instance` is: true for the body's own; false for something it wears
     or carries (an accessory, a Tool, one of CarryVisualService's mounts), whose
     joints are its own business (a hammer's Head is not the avatar's); nil for
     nothing, or for a part that is not in the model at all. ]]
local function ofBody(instance: Instance?, model: Model): boolean?
	local at = instance
	while at and at ~= model do
		if
			at:IsA("Accoutrement")
			or at:IsA("Tool")
			or string.sub(at.Name, 1, #CARRIED_PREFIX) == CARRIED_PREFIX
		then
			return false
		end
		at = at.Parent
	end
	return if at then true else nil
end

--[[ Every joint of the body in `model`, of either kind: the ones that work
     (switched on, both parts there); and all of them by kind and by STATES, each
     named by the part it moves. ]]
local function look(model: Model): ({ Joint }, { [string]: { [string]: { string } } })
	local working: { Joint } = {}
	local names: { [string]: { [string]: { string } } } = {}
	for _, instance in model:GetDescendants() do
		local kind = if instance:IsA("AnimationConstraint")
			then "AnimationConstraint"
			elseif instance:IsA("Motor6D") then "Motor6D"
			else nil
		if not kind or not ofBody(instance, model) then
			continue
		end
		local inst = instance :: any
		local part0: any, part1: any, c0, c1 = nil, nil, CFrame.identity, CFrame.identity
		if kind == "AnimationConstraint" then
			-- Its attachments' own: its Part0, Part1, C0 and C1 only read them back.
			local from, to = inst.Attachment0, inst.Attachment1
			if from and to then
				part0, part1 = from.Parent, to.Parent
				c0, c1 = from.CFrame, to.CFrame
			end
		else
			part0, part1 = inst.Part0, inst.Part1
			c0, c1 = inst.C0, inst.C1
		end
		local in0, in1 = ofBody(part0, model), ofBody(part1, model)
		if in0 == false or in1 == false then
			continue -- it holds something worn or carried, not a limb
		end
		local state = "working"
		if in0 == nil or in1 == nil then
			state = "missing a part"
		elseif inst.Enabled == false then
			state = "switched off"
		else
			table.insert(working, {
				inst = inst,
				kind = kind,
				part0 = part0,
				part1 = part1,
				c0 = c0,
				c1 = c1,
				turned = false,
				offset = nil,
				written = nil,
				base = CFrame.identity,
			})
		end
		local byState = names[kind] or {}
		names[kind] = byState
		byState[state] = byState[state] or {}
		table.insert(byState[state], if part1 then part1.Name else inst.Name)
	end
	return working, names
end

--[[ The joints that hold `model`'s body together: switched on, both parts there,
     and none inside an accessory, a Tool or anything it carries. ]]
function StandInJoints.find(model: Model): { Joint }
	local working = look(model)
	return working
end

--[[ The body joints of `model` in words, for the line that says a copy was
     refused: how many of which kind and in what state, and with `named` which,
     by the part each moves: "15 AnimationConstraint (2 working: Head, LeftFoot;
     13 switched off: ...)". ]]
function StandInJoints.describe(model: Model, named: boolean?): string
	local _, names = look(model)
	local kinds = {}
	for kind, byState in names do
		local count, states = 0, {}
		for _, state in STATES do
			local list = byState[state]
			if list then
				count += #list
				local said = string.format("%d %s", #list, state)
				table.insert(states, if named then said .. ": " .. table.concat(list, ", ") else said)
			end
		end
		table.insert(kinds, string.format("%d %s (%s)", count, kind, table.concat(states, "; ")))
	end
	table.sort(kinds)
	return if #kinds > 0 then table.concat(kinds, " and ") else "no Motor6D and no AnimationConstraint"
end

--[[ The joints of a copy, ready to be turned: every working joint of its body,
     as it rests now. Made once the copy is in the world, before any clip has
     moved it. `late` says its turns are seen a frame after they are asked for
     (see the header). ]]
function StandInJoints.new(copy: Model): StandInJoints
	local list = StandInJoints.find(copy)
	local late = false
	for _, joint in list do
		if joint.kind == "AnimationConstraint" then
			late = true
			if joint.inst.IsKinematic == false then
				joint.inst.IsKinematic = true
			end
			joint.inst.Transform = CFrame.identity
		end
	end
	return setmetatable({
		list = list,
		late = late,
		_moving = {},
		_connection = nil,
		_gone = false,
	}, StandInJoints) :: any
end

--[[ One PreSimulation: every joint asked to turn is written on top of what its
     clip has it at, and one whose turn has gone is put back there and let go. ]]
function StandInJoints._write(self: StandInJoints)
	for joint in self._moving do
		local current: CFrame = joint.inst.Transform
		local last = joint.written
		if last == nil or not current:FuzzyEq(last, OURS) then
			joint.base = current -- the Animator's own, since
		end
		local offset = joint.offset
		if offset then
			local out = offset * joint.base
			joint.inst.Transform = out
			joint.written = out
		else
			joint.inst.Transform = joint.base
			joint.written = nil
			self._moving[joint] = nil
		end
	end
	if next(self._moving) == nil and self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
end

--[[ Turns `joint` by `turn` about `pivot`, a point of the part it hangs from, on
     top of its clip, until it is next turned: a turn that comes to nothing gives
     it back. On a Motor6D at once; on an AnimationConstraint in this frame's
     PreSimulation, which is connected only while a joint is turned. ]]
function StandInJoints.turn(self: StandInJoints, joint: Joint, pivot: Vector3, turn: CFrame)
	if self._gone then
		return
	end
	local c0 = CFrame.new(pivot) * turn * CFrame.new(-pivot) * joint.c0
	if joint.kind == "Motor6D" then
		joint.inst.C0 = c0
		joint.turned = true
		return
	end
	local offset = joint.c0:Inverse() * c0
	if offset:FuzzyEq(CFrame.identity, NO_TURN) then
		joint.offset = nil
		return
	end
	joint.offset = offset
	self._moving[joint] = true
	if not self._connection then
		self._connection = RunService.PreSimulation:Connect(function()
			local written, failure = pcall(self._write, self)
			if not written then
				self:destroy()
				warn(
					"[StandInJoints] a stand-in's joints could not be turned, so it keeps its clips' own pose: "
						.. tostring(failure)
				)
			end
		end)
	end
end

--[[ Every joint back as it was, and nothing written again: called with the copy
     as the cutscene lets go of it, however it ended. ]]
function StandInJoints.destroy(self: StandInJoints)
	if self._gone then
		return
	end
	self._gone = true
	for _, joint in self.list do
		joint.offset = nil
		if joint.turned then
			joint.turned = false
			joint.inst.C0 = joint.c0
		end
	end
	pcall(self._write, self)
	table.clear(self._moving)
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
end

return StandInJoints
