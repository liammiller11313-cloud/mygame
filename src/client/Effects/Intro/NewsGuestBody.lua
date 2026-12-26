--!nonstrict
--[[
	NewsGuestBody: somebody the owner of the place has brought, on the intro's TV: what the
	newsreader at the desk (NewsGuest) and the reporter outside (NewsGuestDana) have in common.

	It finds the model, copies it, leaves out what is not the person, says what every part of it
	hangs on, and puts all of it where a pose has it. The model in the place is only copied.

	── WHAT A PAINTED FACE CANNOT DO ───────────────────────────────────────────
	Most faces in Roblox are a picture: no mouth opens in it and no eye turns. So a guest speaks as
	people in Roblox do, with the head, which goes with every word. Where somebody looks, the head
	looks. A head that has a face to move (FaceControls) moves it as well. And a second picture in
	the head by the name of "Scared" is the face of somebody who knows (`secondFace`).

	── HOW SOMEBODY IS HELD TOGETHER ───────────────────────────────────────────
	Nothing in a ViewportFrame is simulated. So the joints are only read (Shared/Util/PoseRig), and
	every part is anchored and put where the pose has it, the hair with the head. The Humanoid stays:
	without one Roblox draws neither a shirt nor trousers. And a guest stands in a WorldModel, which
	is what a ViewportFrame has for people.

	Somebody made without joints, or with ones nobody can bend, is still the one who was asked for:
	`statue` stands them there in one piece, and only the back and the head move.

	── CLOTHES THAT ARE A MESH OVER THE BODY ───────────────────────────────────
	A Shirt and Pants are painted on the body's parts and need nothing. The newer clothes are a mesh
	with a WrapLayer in it, which Roblox fits over the WrapTargets of the body and then bends with it,
	and it knows what to bend with by the joints between the body's parts. So where somebody has such
	clothes on, or a body of one skin, the joints can stay (`hang`, with `dressed`): every part is anchored, so they hold
	nothing, and the parts are placed as ever. `held` looks whether that is true, and takes them out
	if they pull at each other after all.

	A desk of their own, a camera, a wall: what the model was saved with and is not fixed to the
	person is left out, and the Output says what. Hair and the like that nothing holds is not one of
	those: it goes where the attachment of its name is on the body.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PoseRig = require(Shared.Util.PoseRig)

local CastProps = require(script.Parent.CastProps)

local V, C = Vector3.new, CFrame.new
local rad = math.rad

-- One part of somebody, the bone it goes with and its place on that.
export type Hung = { part: BasePart, bone: string, at: CFrame }
-- One way to put somebody together (`bring`): how to place them, or nil and why it cannot be done. And what is done with that.
type Way = (Model) -> (any, any)
type Placed = (any) -> ()

local NewsGuestBody = {}

-- What a picture has no use for, and what would do something of its own accord.
local LEFT_OUT = {
	"LuaSourceContainer",
	"BackpackItem",
	"Sound",
	"Light",
	"ParticleEmitter",
	"Beam",
	"Trail",
	"Fire",
	"Smoke",
	"Sparkles",
	"LayerCollector",
	"Highlight",
	"ForceField",
	"ClickDetector",
	"ProximityPrompt",
}

-- What is as long as this, and is not fixed to them, is not a thing somebody has on. Long hair may be, whose middle lies against
-- them (nearer than CLOSE), up to LONG.
local BIG, CLOSE, LONG = 3, 0.6, 5.2

-- ── finding somebody ────────────────────────────────────────────────────────

--[[ The models by one of `names` (small letters, without spaces and the like): in Assets, in one of its folders, or beside it,
     which is one slip of the mouse. With `lettersOnly` a number behind the name is no other name. The first is the one that is
     meant, and the next only if that one cannot be shown (`bring`). ]]
function NewsGuestBody.find(names: { [string]: boolean }, lettersOnly: boolean?): { Model }
	local other = if lettersOnly then "%A" else "%W"
	local found: { Model } = {}
	local function among(parent: Instance)
		for _, child in parent:GetChildren() do
			if child:IsA("Model") and names[(string.gsub(string.lower(child.Name), other, ""))] then
				table.insert(found, child)
			end
		end
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if assets then
		among(assets)
		for _, child in assets:GetChildren() do
			if child:IsA("Folder") then
				among(child)
			end
		end
	end
	among(ReplicatedStorage)
	return found
end

local function copyOf(template: Model): Model
	-- (Somebody's avatar, saved out of a running game, is marked as nothing to be copied, part by part.)
	local shut = {}
	local function open(each: Instance)
		if not each.Archivable then
			each.Archivable = true
			table.insert(shut, each)
		end
	end
	open(template)
	for _, each in template:GetDescendants() do
		open(each)
	end
	local copy = template:Clone()
	for _, each in shut do
		each.Archivable = false
	end
	-- The person, where it lies in a group with other things.
	local humanoid = copy:FindFirstChildWhichIsA("Humanoid", true)
	if humanoid and humanoid.Parent ~= copy and humanoid.Parent:IsA("Model") then
		copy = humanoid.Parent
		copy.Parent = nil
	end
	if humanoid then
		-- (Everybody is made one size here, and nothing is to give them another.)
		humanoid.AutomaticScalingEnabled = false
	end
	for _, each in copy:GetDescendants() do
		for _, class in LEFT_OUT do
			if each:IsA(class) then
				each:Destroy()
				break
			end
		end
		-- A joint switched off, or given to the physics there is none of here, is a joint all the same.
		if each:IsA("AnimationConstraint") then
			each.Enabled, each.IsKinematic = true, true
		elseif each:IsA("Motor6D") then
			each.Enabled = true
		end
	end
	return copy
end

-- A part of the body: not a hat that is called like it, and in whatever folder of the model it lies.
function NewsGuestBody.named(model: Model, name: string): BasePart?
	for _, each in model:GetDescendants() do
		if
			each.Name == name
			and each:IsA("BasePart")
			and not each:FindFirstAncestorWhichIsA("Accoutrement")
		then
			return each
		end
	end
	return nil
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
end

local function longest(part: BasePart): number
	return math.max(part.Size.X, part.Size.Y, part.Size.Z)
end

-- How far the middle of `part` is from the nearest point of `other`, and how far `part` itself is from it, about.
local function apart(part: BasePart, other: BasePart): (number, number)
	local function nearest(box: BasePart, point: Vector3): Vector3
		local half = box.Size / 2
		return box.CFrame * box.CFrame:PointToObjectSpace(point):Max(-half):Min(half)
	end
	local there = nearest(other, part.Position)
	return (there - part.Position).Magnitude, (nearest(part, there) - there).Magnitude
end

-- ── the face ────────────────────────────────────────────────────────────────

--[[ What a face that can move does, when it is one: `open` is the mouth, `shut` the lids, `worry` the brows, 0 to 1 each, and
     `look` where the eyes go. Nil for a face that is a picture. ]]
function NewsGuestBody.faceOf(head: Instance): ((number, number, number, Vector2) -> ())?
	local face: any = head:FindFirstChildWhichIsA("FaceControls")
	if not face then
		return nil
	end
	local written: { [string]: number } = {}
	local function set(name: string, value: number)
		value = math.clamp(value, 0, 1)
		if math.abs((written[name] or -1) - value) > 0.01 then
			written[name] = value
			face[name] = value
		end
	end
	return function(open: number, shut: number, worry: number, look: Vector2)
		set("JawDrop", 0.75 * open)
		set("LeftEyeClosed", shut)
		set("RightEyeClosed", shut)
		set("EyesLookRight", look.X)
		set("EyesLookLeft", -look.X)
		set("EyesLookUp", look.Y)
		set("EyesLookDown", -look.Y)
		set("LeftInnerBrowRaiser", worry)
		set("RightInnerBrowRaiser", worry)
	end
end

-- The second face, if somebody has given them one: a function that shows it, or the first again.
function NewsGuestBody.secondFace(head: Instance): ((boolean) -> ())?
	local scared = head:FindFirstChild("Scared")
	if not scared or not scared:IsA("Decal") then
		return nil
	end
	local faces: { [Decal]: number } = {}
	for _, each in head:GetChildren() do
		if each:IsA("Decal") and each ~= scared then
			faces[each] = each.Transparency
		end
	end
	return function(on: boolean)
		scared.Transparency = if on then 0 else 1
		for face, clear in faces do
			face.Transparency = if on then 1 else clear
		end
	end
end

-- ── joints and parts ────────────────────────────────────────────────────────

-- The turn, and no more than that, which takes one direction to another.
function NewsGuestBody.swung(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from.Unit:Dot(to.Unit), -1, 1)))
end

-- Somebody may have posed them by turning the joints. As a body was built, a joint is where the two attachments of its name are.
local function asBuilt(rig: any)
	for _, joint in rig.joints do
		local motor, name = joint.inst, joint.inst.Name .. "RigAttachment"
		local a, b = joint.part0:FindFirstChild(name), joint.part1:FindFirstChild(name)
		if motor:IsA("Motor6D") and a and b and a:IsA("Attachment") and b:IsA("Attachment") then
			motor.C0, motor.C1 = a.CFrame, b.CFrame
		end
	end
end

--[[ The joints of `model` (PoseRig.resolve), with the body as it was built and `tall` studs high by what `length` says of its
     measures. One size for everybody: the pictures are cut for it. Nil and why, for one who cannot be bent. ]]
function NewsGuestBody.rig(model: Model, tall: number, length: (any) -> number): (any, string?)
	local rig, why = PoseRig.resolve(model)
	if not rig then
		return nil, why
	end
	asBuilt(rig)
	-- (Once is enough for nearly everybody. One who came out of an import far too large or too small takes a second step or a third.)
	for _ = 1, 4 do
		local size = math.clamp(tall / length(PoseRig.measure(rig)), 0.1, 10)
		if math.abs(size - 1) <= 0.02 then
			break
		end
		model:ScaleTo(model:GetScale() * size)
		rig, why = PoseRig.resolve(model)
		if not rig then
			break
		end
	end
	return rig, why
end

-- Whether there is a mesh on somebody that Roblox bends by the joints: the newer clothes, or a body made in one skin.
local function bends(model: Model): boolean
	if model:FindFirstChildWhichIsA("WrapLayer", true) or model:FindFirstChildWhichIsA("Bone", true) then
		return true
	end
	for _, each in model:GetDescendants() do
		if each:IsA("MeshPart") then
			local ok, skinned = pcall(function()
				return (each :: any).HasSkinnedMesh
			end)
			if ok and skinned == true then
				return true
			end
		end
	end
	return false
end

--[[ Hair, a hat or the newer clothes that nothing holds, as somebody put together by hand may have them: where the attachment
     of the same name is on the body is where they belong, wherever they lie. They go into `on` as if they were held. ]]
local function putOn(model: Model, bones: { [string]: BasePart }, on: { [BasePart]: BasePart })
	for _, worn in model:GetDescendants() do
		local handle = worn:IsA("Accoutrement") and worn:FindFirstChild("Handle")
		if not handle or not handle:IsA("BasePart") or on[handle] then
			continue
		end
		for _, own in handle:GetChildren() do
			for _, bone in if own:IsA("Attachment") then bones else {} do
				local place = bone:FindFirstChild(own.Name)
				if on[handle] or not place or not place:IsA("Attachment") then
					continue
				end
				local by = bone.CFrame * place.CFrame * (handle.CFrame * own.CFrame):Inverse()
				for _, part in worn:GetDescendants() do
					if part:IsA("BasePart") and not on[part] then
						part.CFrame = by * part.CFrame
						on[part] = bone
					end
				end
			end
		end
	end
end

--[[ Every part of somebody with the bone it goes with, and their bones by name; what is not theirs is gone after it, and
     nothing holds anything any more. `skirt` has what lies across both legs go with the hips, whatever it hangs on.
     `dressed` leaves the joints of somebody in clothes that need them (see above), and answers them. ]]
function NewsGuestBody.hang(
	model: Model,
	rig: any,
	options: { skirt: boolean?, dressed: boolean? }?
): ({ Hung }, { [string]: BasePart }, { Instance })
	local skirt, dressed = options and options.skirt, options and options.dressed
	local bones: { [string]: BasePart } = {}
	for _, joint in rig.joints do
		bones[joint.name] = joint.part1
	end
	local hips = bones.LowerTorso or bones.Torso
	local hung: { Hung } = {}
	local on, joints = CastProps.hangs(model, rig)
	putOn(model, bones, on)
	local left: { string } = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local bone = on[part]
		if part ~= rig.root and (not bone or bone == rig.root) then
			-- Nothing holds it, or only the root does, which does not bend with them: it goes with what it lies against.
			local free = not bone
			local long = if part:FindFirstAncestorWhichIsA("Accoutrement") then 0 else longest(part)
			local least = math.huge
			for other, itself in on do
				if other ~= itself or other == rig.root then
					continue
				end
				local far, gap = apart(part, other)
				if free and (gap > 0.3 or long > (if far < CLOSE then LONG else BIG)) then
					continue
				end
				-- (Of two it lies in, the one whose middle is nearer.)
				far += 0.01 * (other.Position - part.Position).Magnitude
				if far < least then
					least, bone = far, other
				end
			end
		end
		if not bone then
			-- A desk of their own, or a camera: what the model was saved with, and not the person.
			if part.Transparency < 1 and #left < 6 then
				local worn = part:FindFirstAncestorWhichIsA("Accoutrement")
				table.insert(left, if worn then worn.Name else part.Name)
			end
			part:Destroy()
			continue
		end
		if skirt and part ~= bone and string.find(bone.Name, "Leg", 1, true) then
			-- (Its middle is between the legs, and it is wider than one.)
			local at, half = hips.CFrame:ToObjectSpace(part.CFrame), part.Size / 2
			local wide = math.abs(at.XVector.X) * half.X
				+ math.abs(at.YVector.X) * half.Y
				+ math.abs(at.ZVector.X) * half.Z
			if math.abs(at.X) < 0.25 * hips.Size.X and wide > 0.6 * bone.Size.X then
				bone = hips
			end
		end
		still(part)
		table.insert(hung, { part = part, bone = bone.Name, at = bone.CFrame:ToObjectSpace(part.CFrame) })
	end
	if #left > 0 then
		print(
			string.format(
				"[Intro] left out of %s, for nothing holds it: %s",
				model.Name,
				table.concat(left, ", ")
			)
		)
	end
	local humanoid = rig.humanoid
	humanoid.BreakJointsOnDeath, humanoid.RequiresNeck = false, false
	if dressed and bends(model) then
		return hung, bones, joints
	end
	-- They are asked for their frames for as long as the guest is there, and hold nothing any more.
	for _, joint in joints do
		joint.Parent = nil
	end
	return hung, bones, {}
end

-- Every part where its bone is.
function NewsGuestBody.place(hung: { Hung }, frames: { [string]: CFrame })
	for _, each in hung do
		each.part.CFrame = frames[each.bone] * each.at
	end
end

--[[ Whether every part is where it was just put. Joints that stayed in somebody are to hold nothing, and one that pulls the
     other parts along would have them in pieces: then they go, and the clothes hang as they may. ]]
function NewsGuestBody.held(hung: { Hung }, frames: { [string]: CFrame }, joints: { Instance }): boolean
	for _, each in hung do
		if not each.part.CFrame:FuzzyEq(frames[each.bone] * each.at, 0.01) then
			for _, joint in joints do
				joint.Parent = nil
			end
			return false
		end
	end
	return true
end

-- ── one who cannot be bent ──────────────────────────────────────────────────

--[[ `model` in one piece, for one who cannot be bent, `tall` studs from the soles to the crown. It turns about a point `legs`
     over its soles, which stands `hips` over the frame it is given, and what is as high as the head goes with the head. ]]
function NewsGuestBody.statue(
	model: Model,
	tall: number,
	hips: number,
	legs: number
): (((CFrame, any) -> ())?, string?)
	local parts: { BasePart } = {}
	for _, each in model:GetDescendants() do
		if each:IsA("BasePart") then
			still(each)
			table.insert(parts, each)
		end
	end
	local head = NewsGuestBody.named(model, "Head")
	local body = NewsGuestBody.named(model, "HumanoidRootPart")
		or NewsGuestBody.named(model, "UpperTorso")
		or NewsGuestBody.named(model, "Torso")
		or head
	-- Which way they look and which way the head is. They may lie in the folder as they were dropped there: the body says it.
	-- What has no part of a body's name stands on the floor.
	local turn = (if body then body.CFrame else model:GetPivot()).Rotation
	if not body then
		local look = V(turn.LookVector.X, 0, turn.LookVector.Z)
		turn = if look.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, look) else CFrame.identity
	end
	local up = turn.UpVector
	-- The highest and the lowest of what can be seen of some of them.
	local function span(list: { BasePart }): (number, number)
		local low, high = math.huge, -math.huge
		for _, part in list do
			if part.Transparency < 1 then
				local cf, half = part.CFrame, part.Size / 2
				local far = math.abs(cf.XVector:Dot(up)) * half.X
					+ math.abs(cf.YVector:Dot(up)) * half.Y
					+ math.abs(cf.ZVector:Dot(up)) * half.Z
				local at = cf.Position:Dot(up)
				low, high = math.min(low, at - far), math.max(high, at + far)
			end
		end
		return low, high
	end
	local function measured(): (number, number, number)
		local low, high = span(parts)
		if not head then
			return low, high, high
		end
		-- (What stands up on the head is a hat.)
		local chin, crown = span({ head })
		return low, crown, chin
	end
	local low, high = measured()
	if low >= high then
		return nil, "there is nothing in it to be seen"
	end
	model:ScaleTo(model:GetScale() * math.clamp(tall / (high - low), 0.05, 20))
	local soles, _, chin = measured()
	local middle = (head or parts[1]).Position
	local from = C(middle + up * (soles - middle:Dot(up))) * turn
	local neck = chin - soles
	local stands = {}
	for _, part in parts do
		local at = from:ToObjectSpace(part.CFrame)
		table.insert(stands, { part = part, at = at, high = at.Position.Y > neck })
	end

	local function turned(angles: Vector3): CFrame
		return CFrame.Angles(rad(angles.X), rad(angles.Y), rad(angles.Z))
	end
	return function(at: CFrame, how: any)
		local below = at * C(0, hips, 0) * turned(how.trunk) * turned(how.waist) * C(0, -legs, 0)
		local above = below * C(0, neck, 0) * turned(how.neck) * C(0, -neck, 0)
		for _, each in stands do
			each.part.CFrame = (if each.high then above else below) * each.at
		end
	end
end

-- ── bringing somebody in ────────────────────────────────────────────────────

--[[ A copy of the first of `templates` that can be shown, put together by the first of `ways` which can: the template, the copy,
     what that way answered, and why the ways before it could not. Each way gets a copy of its own, answers how to place it (a
     function) or nil and why, and is tried with `once`, before anybody sees it: what cannot be done throws there. About a
     template that cannot be shown the Output says that it `cannot`, and why. ]]
function NewsGuestBody.bring(
	templates: { Model },
	ways: { Way },
	cannot: string,
	once: Placed
): (Model?, Model?, any, string?)
	for _, template in templates do
		local why = nil
		for _, way in ways do
			local model = copyOf(template)
			local ok, answer, more = pcall(function()
				local made, other = way(model)
				if made then
					once(made)
				end
				return made, other
			end)
			if ok and answer then
				return template, model, answer, why
			end
			why = why or tostring(if ok then more else answer)
			model:Destroy()
		end
		warn(string.format("[Intro] %s %s: %s", template:GetFullName(), cannot, tostring(why)))
	end
	return nil
end

--[[ Puts `model` into a world of its own in the picture `frame`, as a person who is only looked at. The clothes, the face and
     the hair are asked for now: nobody is drawn before they are on, and they would come on without them. ]]
function NewsGuestBody.show(model: Model, frame: ViewportFrame): WorldModel
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		pcall(function()
			humanoid.EvaluateStateMachine = false
		end)
	end
	local world = Instance.new("WorldModel")
	world.Name = "Guest"
	model.Parent = world
	world.Parent = frame
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, model:GetDescendants())
	end)
	return world
end

--[[ How far a mouth is open and whether somebody is speaking, 0 to 1 each, out of what comes a letter at a time: a head is
     heavier than that. The third is how long ago it was asked last. ]]
function NewsGuestBody.voice(): (any) -> (number, number, number)
	local last, open, speaks = -math.huge, 0, 0
	return function(state)
		local t = state.t
		local gone = math.clamp(t - last, 0, 0.1)
		last = t
		local saying = state.mouth or 0
		open += (saying - open) * (1 - math.exp(-gone * 13))
		speaks += ((if saying > 0.02 then 1 else 0) - speaks) * (1 - math.exp(-gone * 5))
		return open, speaks, gone
	end
end

return NewsGuestBody
